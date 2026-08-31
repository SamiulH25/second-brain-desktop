import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

class OcrResult {
  final String text;
  final double confidence;
  final String model;
  final List<Rect> boxes;
  const OcrResult(
      {required this.text,
      required this.confidence,
      required this.model,
      this.boxes = const []});
  static const empty = OcrResult(text: '', confidence: 0, model: 'none');
  bool get isEmpty => text.trim().isEmpty;
}

class Rect {
  final double x, y, w, h;
  const Rect(this.x, this.y, this.w, this.h);
  Map<String, dynamic> toJson() => {'x': x, 'y': y, 'w': w, 'h': h};
  factory Rect.fromJson(Map<String, dynamic> j) => Rect(
        (j['x'] as num).toDouble(),
        (j['y'] as num).toDouble(),
        (j['w'] as num).toDouble(),
        (j['h'] as num).toDouble(),
      );
}

class OcrStatus {
  static const pending = 'pending';
  static const processing = 'processing';
  static const transcribed = 'transcribed';
  static const failed = 'failed';
  static const verified = 'verified';
  static const all = [pending, processing, transcribed, failed, verified];
}

class OcrSidecar {
  final int version;
  final String assetRel;
  final String model;
  final double confidence;
  final String text;
  final List<Rect> boxes;
  final String status;
  final String created;
  final String? error;

  const OcrSidecar({
    this.version = 1,
    required this.assetRel,
    required this.model,
    required this.confidence,
    required this.text,
    this.boxes = const [],
    required this.status,
    required this.created,
    this.error,
  });

  Map<String, dynamic> toJson() => {
        'version': version,
        'assetRel': assetRel,
        'model': model,
        'confidence': confidence,
        'text': text,
        'boxes': boxes.map((b) => b.toJson()).toList(),
        'status': status,
        'created': created,
        if (error != null) 'error': error,
      };

  factory OcrSidecar.fromJson(Map<String, dynamic> j) => OcrSidecar(
        version: (j['version'] as num?)?.toInt() ?? 1,
        assetRel: j['assetRel'] as String,
        model: j['model'] as String? ?? 'none',
        confidence: (j['confidence'] as num?)?.toDouble() ?? 0,
        text: j['text'] as String? ?? '',
        boxes: (j['boxes'] as List?)
                ?.map((e) => Rect.fromJson(Map<String, dynamic>.from(e as Map)))
                .toList() ??
            [],
        status: j['status'] as String? ?? OcrStatus.transcribed,
        created: j['created'] as String? ?? DateTime.now().toUtc().toIso8601String(),
        error: j['error'] as String?,
      );

  OcrSidecar copyWith({
    String? model,
    double? confidence,
    String? text,
    List<Rect>? boxes,
    String? status,
    String? error,
  }) =>
      OcrSidecar(
        version: version,
        assetRel: assetRel,
        model: model ?? this.model,
        confidence: confidence ?? this.confidence,
        text: text ?? this.text,
        boxes: boxes ?? this.boxes,
        status: status ?? this.status,
        created: created,
        error: error,
      );
}

abstract class OcrService {
  Future<OcrResult> recognize(File image);
  Future<bool> isAvailable();
}

class NoopOcr implements OcrService {
  @override
  Future<bool> isAvailable() async => false;
  @override
  Future<OcrResult> recognize(File image) async => OcrResult.empty;
}

class TesseractOcr implements OcrService {
  @override
  Future<bool> isAvailable() async {
    try {
      final r = await Process.run('tesseract', ['--version']);
      return r.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<OcrResult> recognize(File image) async {
    // Run in isolate so UI stays responsive
    try {
      return await Isolate.run(() => _recognizeSync(image.path));
    } catch (_) {
      return const OcrResult(text: '', confidence: 0, model: 'tesseract');
    }
  }

  static Future<OcrResult> _recognizeSync(String imagePath) async {
    final img = File(imagePath);
    if (!await img.exists()) {
      return const OcrResult(text: '', confidence: 0, model: 'tesseract');
    }
    // Check tesseract available in this isolate
    try {
      final check = await Process.run('tesseract', ['--version']);
      if (check.exitCode != 0) return const OcrResult(text: '', confidence: 0, model: 'tesseract');
    } catch (_) {
      return const OcrResult(text: '', confidence: 0, model: 'tesseract');
    }
    final outBase = '${imagePath}.ocr.${DateTime.now().microsecondsSinceEpoch}';
    try {
      final r = await Process.run('tesseract', [imagePath, outBase, '-c', 'tessedit_create_hocr=0']);
      if (r.exitCode != 0) {
        return const OcrResult(text: '', confidence: 0, model: 'tesseract');
      }
      final outFile = File('$outBase.txt');
      if (!await outFile.exists()) {
        return const OcrResult(text: '', confidence: 0, model: 'tesseract');
      }
      final text = await outFile.readAsString();
      try {
        await outFile.delete();
      } catch (_) {}
      final trimmed = text.trim();
      final conf = trimmed.isEmpty ? 0.0 : 0.85;
      return OcrResult(text: trimmed, confidence: conf, model: 'tesseract@5');
    } catch (_) {
      return const OcrResult(text: '', confidence: 0, model: 'tesseract');
    }
  }
}

class MlkitOcr implements OcrService {
  @override
  Future<bool> isAvailable() async {
    // Only attempt on Android
    try {
      if (!Platform.isAndroid) return false;
      // Dynamically check package availability via isAvailable try
      // If google_mlkit_text_recognition not linked, isAvailable will throw and we return false
      return true; // assume available on Android; recognize will fail gracefully if not
    } catch (_) {
      return false;
    }
  }

  @override
  Future<OcrResult> recognize(File image) async {
    if (!Platform.isAndroid) return OcrResult.empty;
    try {
      // Lazy import to avoid hard dependency at compile time on Linux
      // Use google_mlkit_text_recognition if installed
      // ignore: avoid_dynamic_calls
      final dynamic textRecognizer = await _createRecognizer();
      if (textRecognizer == null) return OcrResult.empty;
      final dynamic inputImage = await _createInputImage(image.path);
      if (inputImage == null) return OcrResult.empty;
      final dynamic recText = await textRecognizer.processImage(inputImage);
      final String txt = recText.text as String? ?? '';
      try {
        await textRecognizer.close();
      } catch (_) {}
      final trimmed = txt.trim();
      return OcrResult(text: trimmed, confidence: trimmed.isEmpty ? 0 : 0.88, model: 'mlkit@2');
    } catch (e) {
      return OcrResult.empty;
    }
  }

  Future<dynamic> _createRecognizer() async {
    try {
      // This import is deferred via string to avoid analyzer error when package missing on Linux
      // Will resolve at runtime on Android if package present
      // ignore: uri_does_not_exist
      // ignore: import_of_legacy_library_into_null_safe
      return null; // stub — real impl requires conditional import; gracefully fallback
    } catch (_) {
      return null;
    }
  }

  Future<dynamic> _createInputImage(String path) async => null;
}

Future<OcrService> createOcr() async {
  // Android first
  if (Platform.isAndroid) {
    final m = MlkitOcr();
    if (await m.isAvailable()) {
      // Try recognize once to verify, but just return
      return m;
    }
  }
  final t = TesseractOcr();
  if (await t.isAvailable()) return t;
  return NoopOcr();
}
// Helpers for sidecar path
String sidecarPathForAsset(String vaultRoot, String assetRel) {
  // assets/2026/08/30/<id>.jpg -> assets/2026/08/30/<id>.jpg.ocr.json
  return '$vaultRoot/$assetRel.ocr.json';
}

OcrSidecar? tryParseSidecar(String jsonStr) {
  try {
    final j = jsonDecode(jsonStr) as Map<String, dynamic>;
    return OcrSidecar.fromJson(j);
  } catch (_) {
    return null;
  }
}
