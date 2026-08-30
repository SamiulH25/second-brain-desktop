import 'dart:io';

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
}

class Rect {
  final double x, y, w, h;
  const Rect(this.x, this.y, this.w, this.h);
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
    final available = await isAvailable();
    if (!available) return OcrResult.empty;
    final tmp = File('${image.path}.ocr.txt');
    try {
      final r = await Process.run('tesseract', [
        image.path,
        tmp.path.replaceAll('.txt', ''),
        '-c',
        'tessedit_create_hocr=0'
      ]);
      if (r.exitCode != 0)
        return const OcrResult(text: '', confidence: 0, model: 'tesseract');
      final outFile = File('${tmp.path.replaceAll('.txt', '')}.txt');
      if (!await outFile.exists())
        return const OcrResult(text: '', confidence: 0, model: 'tesseract');
      final text = await outFile.readAsString();
      try {
        await outFile.delete();
      } catch (_) {}
      final conf = text.trim().isEmpty ? 0.0 : 0.85;
      return OcrResult(
          text: text.trim(), confidence: conf, model: 'tesseract@5');
    } catch (_) {
      return const OcrResult(text: '', confidence: 0, model: 'tesseract');
    }
  }
}

// factory picks best available on Linux, Noop on other where MLKit would go
Future<OcrService> createOcr() async {
  final t = TesseractOcr();
  if (await t.isAvailable()) return t;
  return NoopOcr();
}
