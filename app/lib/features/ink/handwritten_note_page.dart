import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path/path.dart' as p;
import '../../core/vault/vault.dart';
import '../../core/ocr/ocr.dart';
import '../../core/ocr/ocr_queue.dart';
import 'ink_canvas.dart';

/// Tablet-first handwritten note editor for S6 Lite + S Pen.
/// Performance: RepaintBoundary-isolated canvas, coalesced points, debounced vault writes (800ms), no per-frame allocation.
class HandwrittenNotePage extends StatefulWidget {
  final Vault vault;
  final OcrService? ocrService;
  final OcrQueue? ocrQueue;
  final VaultNote? existing;
  const HandwrittenNotePage({super.key, required this.vault, this.ocrService, this.ocrQueue, this.existing});

  @override
  State<HandwrittenNotePage> createState() => _HandwrittenNotePageState();
}

class _HandwrittenNotePageState extends State<HandwrittenNotePage> {
  final titleCtrl = TextEditingController();
  InkDocument doc = const InkDocument();
  bool isEraser = false;
  Color penColor = const Color(0xFF000000);
  double penWidth = 2.6;
  int historyIndex = 0;
  final List<InkDocument> _history = [];
  bool _saving = false;
  Timer? _debounce;
  bool _dirty = false;
  VaultNote? _note;

  @override
  void initState() {
    super.initState();
    _note = widget.existing;
    titleCtrl.text = _note?.title ?? '';
    if (_note != null) {
      _loadInk();
    } else {
      doc = InkDocument(size: _tabletSize());
      _history.add(doc);
    }
    titleCtrl.addListener(() => _scheduleSave());
  }

  Size _tabletSize() {
    // S6 Lite: use available screen minus chrome, keep 1:1.6 ratio like A4
    final w = MediaQueryData.fromView(View.of(context)).size.width;
    // On tablet, canvas width = screen - 32 padding, height ~ 1.4*width
    final cw = (w - 32).clamp(600, 1600).toDouble();
    return Size(cw, cw * 1.45);
  }

  Future<void> _loadInk() async {
    final note = _note!;
    // Find .ink.json among assetRefs or inline
    final candidates = <String>[];
    final src = note.frontmatter['source'];
    if (src is Map && src['assetRefs'] is List) {
      candidates.addAll((src['assetRefs'] as List).map((e) => e.toString()));
    }
    candidates.addAll(RegExp(r'assets\/[^\s\)\"\]]+').allMatches(note.raw).map((m) => m.group(0)!));
    final inkRel = candidates.firstWhere((e) => e.endsWith('.ink.json'), orElse: () => '');
    if (inkRel.isNotEmpty) {
      final loaded = await InkDocument.load(widget.vault.path, inkRel);
      if (loaded != null) {
        setState(() {
          doc = loaded;
          _history.clear();
          _history.add(doc);
          historyIndex = 0;
        });
        return;
      }
    }
    // No ink yet — create empty sized to previous
    setState(() {
      doc = InkDocument(size: _tabletSize());
      _history.add(doc);
    });
  }

  void _scheduleSave() {
    if (_dirty) return; // already scheduled
    _dirty = true;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), () async {
      _dirty = false;
      await _save(silent: true);
    });
  }

  Future<void> _save({bool silent = false}) async {
    if (_saving) return;
    _saving = true;
    if (!silent && mounted) setState(() {});
    try {
      final title = titleCtrl.text.trim().isEmpty ? 'Handwritten ${DateTime.now().toIso8601String().substring(0, 10)}' : titleCtrl.text.trim();
      // Save ink.json
      final base = title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
      final safeBase = base.isEmpty ? 'ink-${DateTime.now().millisecondsSinceEpoch}' : '${base.substring(0, base.length.clamp(0, 30))}-${DateTime.now().millisecondsSinceEpoch % 10000}';
      final inkRel = await doc.save(widget.vault.path, safeBase);
      final pngRel = await exportInkPng(doc, widget.vault.path, safeBase);
      if (pngRel == null) {
        if (!silent && mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to export PNG')));
        return;
      }
      final assetRefs = <String>[pngRel, inkRel];
      if (_note == null) {
        final body = '# $title\n\n![[ $pngRel ]]\n\n*ink: [[ $inkRel ]]*\n';
        final rel = await widget.vault.createNote(title: title, body: body, tags: ['handwritten'], source: {'type': 'handwritten', 'assetRefs': assetRefs, 'ocrStatus': OcrStatus.pending});
        _note = await widget.vault.read(rel);
        // enqueue OCR for png
        widget.ocrQueue?.enqueue(pngRel, rel);
        if (pngRel.isNotEmpty) {
          final sc = OcrSidecar(assetRel: pngRel, model: 'pending', confidence: 0, text: '', status: OcrStatus.pending, created: DateTime.now().toUtc().toIso8601String());
          await widget.vault.writeOcrSidecar(sc);
        }
      } else {
        // update existing note's body to reference new png if changed
        final existing = await widget.vault.read(_note!.path);
        if (existing == null) return;
        final newBody = _updateBodyWithAsset(existing.body, pngRel, inkRel);
        final src = Map<String, dynamic>.from((existing.frontmatter['source'] as Map?) ?? {});
        final refs = <String>{...assetRefs};
        // preserve old refs but ensure new ones added
        if (src['assetRefs'] is List) refs.addAll((src['assetRefs'] as List).map((e) => e.toString()));
        src['assetRefs'] = refs.toList();
        src['ocrStatus'] = OcrStatus.pending;
        src['type'] = 'handwritten';
        await widget.vault.updateNote(existing, newTitle: title, newBody: newBody, newSource: src);
        _note = await widget.vault.read(existing.path);
        widget.ocrQueue?.enqueue(pngRel, existing.path);
        final sc = OcrSidecar(assetRel: pngRel, model: 'pending', confidence: 0, text: '', status: OcrStatus.pending, created: DateTime.now().toUtc().toIso8601String());
        await widget.vault.writeOcrSidecar(sc);
      }
      if (!silent && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Saved $title'), backgroundColor: const Color(0xFF1A2E1F)));
      }
    } finally {
      _saving = false;
      if (mounted) setState(() {});
    }
  }

  String _updateBodyWithAsset(String body, String pngRel, String inkRel) {
    // Replace first ![[assets/...png]] or append
    final pngRe = RegExp(r'!\[\[\s*assets\/[^\]]+\.png\s*\]\]');
    final inkRe = RegExp(r'\*ink:.*\*');
    var out = body;
    if (pngRe.hasMatch(out)) {
      out = out.replaceFirst(pngRe, '![[ $pngRel ]]');
    } else {
      out = out.trimRight() + '\n\n![[ $pngRel ]]';
    }
    if (inkRe.hasMatch(out)) {
      out = out.replaceFirst(inkRe, '*ink: [[ $inkRel ]]*');
    } else {
      out = out + '\n\n*ink: [[ $inkRel ]]*';
    }
    return out;
  }

  void _undo() {
    if (historyIndex <= 0) return;
    setState(() {
      historyIndex--;
      doc = _history[historyIndex];
    });
    _scheduleSave();
  }

  void _redo() {
    if (historyIndex >= _history.length - 1) return;
    setState(() {
      historyIndex++;
      doc = _history[historyIndex];
    });
    _scheduleSave();
  }

  void _onDocChanged(InkDocument nd) {
    // Power: limit history to 40 steps, drop oldest
    if (_history.length > 40) _history.removeAt(0);
    // truncate redo stack
    if (historyIndex < _history.length - 1) _history.removeRange(historyIndex + 1, _history.length);
    _history.add(nd);
    historyIndex = _history.length - 1;
    doc = nd;
    _scheduleSave();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    titleCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isTablet = MediaQuery.sizeOf(context).width >= 600;
    return Scaffold(
      backgroundColor: const Color(0xFF0E0D12),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0E0D12),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed: () async {
          if (_dirty) await _save(silent: true);
          if (mounted) Navigator.pop(context, _note);
        }),
        title: SizedBox(
          height: 36,
          child: TextField(
            controller: titleCtrl,
            style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
            decoration: InputDecoration(
              hintText: 'Handwritten note…',
              hintStyle: GoogleFonts.inter(color: Colors.grey[600], fontSize: 16),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            ),
          ),
        ),
        actions: [
          IconButton(icon: Icon(Icons.undo, color: historyIndex > 0 ? Colors.white : Colors.grey[700]), onPressed: _undo),
          IconButton(icon: Icon(Icons.redo, color: historyIndex < _history.length - 1 ? Colors.white : Colors.grey[700]), onPressed: _redo),
          const SizedBox(width: 4),
          FilledButton.icon(
            onPressed: _saving ? null : () => _save(silent: false),
            icon: _saving ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.save, size: 16),
            label: Text(_saving ? 'Saving…' : 'Save', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600)),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF8B7FF5), foregroundColor: Colors.white, minimumSize: const Size(0, 34)),
          ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(preferredSize: const Size.fromHeight(1), child: Container(height: 1, color: const Color(0xFF2A2835))),
      ),
      body: Column(children: [
        // Toolbar — S Pen optimized: large hit targets, eraser via button also, pen palette
        Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: const Color(0xFF14131A), border: Border(bottom: BorderSide(color: const Color(0xFF2A2835)))),
          child: Row(children: [
            _toolBtn(Icons.edit, !isEraser, () => setState(() => isEraser = false), tip: 'Pen (S Pen button also)'),
            const SizedBox(width: 8),
            _toolBtn(Icons.auto_fix_normal, isEraser, () => setState(() => isEraser = true), tip: 'Eraser — drag over strokes. S Pen button+drag also.'),
            const SizedBox(width: 12),
            Container(width: 1, height: 24, color: const Color(0xFF2A2835)),
            const SizedBox(width: 12),
            // Colors — high contrast for handwriting
            for (final c in [Colors.black, const Color(0xFF1E3A8A), const Color(0xFFB91C1C), const Color(0xFF166534)])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: InkWell(
                  onTap: () => setState(() => penColor = c),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(width: 28, height: 28, decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: penColor == c ? const Color(0xFF8B7FF5) : Colors.white24, width: penColor == c ? 3 : 1))),
                ),
              ),
            const SizedBox(width: 8),
            // Width
            PopupMenuButton<double>(
              initialValue: penWidth,
              onSelected: (v) => setState(() => penWidth = v),
              itemBuilder: (_) => [1.8, 2.6, 3.8, 5.2].map((w) => PopupMenuItem(value: w, child: Row(children: [Container(width: 24, height: w, decoration: BoxDecoration(color: penColor, borderRadius: BorderRadius.circular(2))), const SizedBox(width: 8), Text('${w.toStringAsFixed(1)} pt', style: GoogleFonts.inter(fontSize: 12))]))).toList(),
              child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: const Color(0xFF1E1D26), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF2A2835))), child: Row(children: [Icon(Icons.line_weight, size: 14, color: Colors.grey[400]), const SizedBox(width: 6), Text('${penWidth.toStringAsFixed(1)}', style: GoogleFonts.jetBrainsMono(fontSize: 12, color: Colors.white))])),
            ),
            const Spacer(),
            if (isTablet) Text('S Pen • pressure • button eraser • palm rejection', style: GoogleFonts.jetBrainsMono(fontSize: 10, color: Colors.grey[600])),
          ]),
        ),
        Expanded(
          child: Container(
            color: const Color(0xFF1A1820),
            alignment: Alignment.topCenter,
            child: SingleChildScrollView(
              scrollDirection: Axis.vertical,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Container(
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 18, offset: const Offset(0, 6))]),
                    child: InkCanvas(initial: doc, onChanged: _onDocChanged, eraser: isEraser, penColor: penColor, penWidth: penWidth),
                  ),
                ),
              ),
            ),
          ),
        ),
        // Bottom hint for S6 Lite
        Container(
          height: 28,
          color: const Color(0xFF0E0D12),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [
            Icon(Icons.lightbulb_outline, size: 12, color: Colors.grey[600]),
            const SizedBox(width: 6),
            Text('Tip: rest palm — S Pen auto-rejects touch. Hold side button to erase.', style: GoogleFonts.inter(fontSize: 10, color: Colors.grey[600])),
            const Spacer(),
            Text('${doc.strokes.length} strokes • ${(_history.length)} history', style: GoogleFonts.jetBrainsMono(fontSize: 10, color: Colors.grey[700])),
          ]),
        ),
      ]),
    );
  }

  Widget _toolBtn(IconData icon, bool sel, VoidCallback tap, {String? tip}) => Tooltip(
        message: tip ?? '',
        child: InkWell(
          onTap: tap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: sel ? const Color(0xFF8B7FF5) : const Color(0xFF1E1D26), borderRadius: BorderRadius.circular(10), border: Border.all(color: sel ? const Color(0xFF8B7FF5) : const Color(0xFF2A2835))),
            child: Icon(icon, size: 18, color: sel ? Colors.white : Colors.grey[400]),
          ),
        ),
      );
}
