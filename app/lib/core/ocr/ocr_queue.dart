import 'dart:async';
import 'dart:io';
import 'package:path/path.dart' as p;

import '../vault/vault.dart';
import 'ocr.dart';

class OcrJob {
  final String assetRel;
  final String notePath;
  OcrJob({required this.assetRel, required this.notePath});
}

class OcrQueue {
  final Vault vault;
  final OcrService ocr;
  final List<OcrJob> _queue = [];
  bool _processing = false;
  final Set<String> _enqueued = {};

  // Called after each job completes to let UI reload
  Future<void> Function()? onQueueDrained;

  OcrQueue({required this.vault, required this.ocr});

  bool get isProcessing => _processing;
  int get pendingCount => _queue.length;

  void enqueue(String assetRel, String notePath) {
    final key = '$assetRel::$notePath';
    if (_enqueued.contains(key)) return;
    _enqueued.add(key);
    _queue.add(OcrJob(assetRel: assetRel, notePath: notePath));
    _processNext();
  }

  void enqueueAll(VaultNote note) {
    for (final rel in note.assetRefs) {
      enqueue(rel, note.path);
    }
  }

  Future<void> recoverPending() async {
    final notes = await vault.scan();
    for (final n in notes) {
      if (!n.isHandwritten) continue;
      final status = n.ocrStatus;
      if (status == OcrStatus.pending || status == OcrStatus.processing || status == OcrStatus.failed) {
        for (final rel in n.assetRefs) {
          final sc = await vault.readOcrSidecar(rel);
          // If sidecar exists and transcribed, mark transcribed and skip
          if (sc != null && sc.status == OcrStatus.transcribed && sc.text.trim().isNotEmpty) {
            await vault.updateNoteOcrStatus(n, rel, OcrStatus.transcribed, model: sc.model, confidence: sc.confidence);
            continue;
          }
          // Enqueue if no sidecar or still pending
          if (sc == null || sc.status == OcrStatus.pending || sc.status == OcrStatus.failed) {
            enqueue(rel, n.path);
          }
        }
      }
    }
  }

  Future<void> _processNext() async {
    if (_processing) return;
    if (_queue.isEmpty) {
      if (onQueueDrained != null) await onQueueDrained!.call();
      return;
    }
    _processing = true;
    final job = _queue.removeAt(0);
    final key = '${job.assetRel}::${job.notePath}';
    try {
      // Update status to processing
      final note = await vault.read(job.notePath);
      if (note != null) {
        await vault.updateNoteOcrStatus(note, job.assetRel, OcrStatus.processing);
      }

      final file = File(p.join(vault.path, job.assetRel));
      if (!await file.exists()) {
        // Asset missing -> failed
        if (note != null) {
          await vault.updateNoteOcrStatus(note, job.assetRel, OcrStatus.failed);
          final sc = OcrSidecar(
            assetRel: job.assetRel,
            model: 'none',
            confidence: 0,
            text: '',
            status: OcrStatus.failed,
            created: DateTime.now().toUtc().toIso8601String(),
            error: 'asset missing',
          );
          await vault.writeOcrSidecar(sc);
        }
        _enqueued.remove(key);
        _processing = false;
        _processNext();
        return;
      }

      final available = await ocr.isAvailable();
      if (!available) {
        // No OCR engine -> keep pending, write empty sidecar with failed
        if (note != null) {
          await vault.updateNoteOcrStatus(note, job.assetRel, OcrStatus.failed, model: 'none', confidence: 0);
          final sc = OcrSidecar(
            assetRel: job.assetRel,
            model: 'none',
            confidence: 0,
            text: '',
            status: OcrStatus.failed,
            created: DateTime.now().toUtc().toIso8601String(),
            error: 'no ocr engine available',
          );
          await vault.writeOcrSidecar(sc);
        }
        _enqueued.remove(key);
        _processing = false;
        _processNext();
        return;
      }

      final result = await ocr.recognize(file);

      final status = result.isEmpty ? OcrStatus.failed : OcrStatus.transcribed;
      final sidecar = OcrSidecar(
        assetRel: job.assetRel,
        model: result.model,
        confidence: result.confidence,
        text: result.text,
        boxes: result.boxes,
        status: status,
        created: DateTime.now().toUtc().toIso8601String(),
        error: result.isEmpty ? 'empty result' : null,
      );
      await vault.writeOcrSidecar(sidecar);

      if (note != null) {
        await vault.updateNoteOcrStatus(note, job.assetRel, status, model: result.model, confidence: result.confidence);
      }
    } catch (e) {
      try {
        final note = await vault.read(job.notePath);
        if (note != null) {
          await vault.updateNoteOcrStatus(note, job.assetRel, OcrStatus.failed);
          final sc = OcrSidecar(
            assetRel: job.assetRel,
            model: 'error',
            confidence: 0,
            text: '',
            status: OcrStatus.failed,
            created: DateTime.now().toUtc().toIso8601String(),
            error: e.toString(),
          );
          await vault.writeOcrSidecar(sc);
        }
      } catch (_) {}
    } finally {
      _enqueued.remove(key);
      _processing = false;
      // Next
      Future.microtask(_processNext);
    }
  }

  void clear() {
    _queue.clear();
    _enqueued.clear();
  }
}
