import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/core/vault/vault.dart';
import 'package:second_brain/core/ocr/ocr.dart';

void main() {
  test('frontmatter round-trip with quotes and colons', () async {
    final dir = await Directory.systemTemp.createTemp('vault_test');
    final v = Vault(path: dir.path);
    final rel = await v.createNote(title: 'Meeting: 10:00 #todo', body: '# Hello\n\n[[link]]', tags: ['a:b'], source: {'type': 'typed'});
    final note = await v.read(rel);
    expect(note, isNotNull);
    expect(note!.title, 'Meeting: 10:00 #todo');
    expect(note.frontmatter['title'], 'Meeting: 10:00 #todo');
    // rewrite with same content -> hash stable
    final h1 = v.hash(note.raw);
    await v.write(rel, note.raw);
    final h2 = v.hash((await v.read(rel))!.raw);
    expect(h1, h2);
  });

  test('OcrSidecar json round-trip', () {
    final sc = OcrSidecar(assetRel: 'assets/2026/08/30/x.jpg', model: 'tesseract@5', confidence: 0.9, text: 'hello', status: OcrStatus.transcribed, created: DateTime.now().toUtc().toIso8601String());
    final j = sc.toJson();
    final back = OcrSidecar.fromJson(j);
    expect(back.text, 'hello');
    expect(back.confidence, 0.9);
  });

  test('vault scan sorts by updated desc', () async {
    final dir = await Directory.systemTemp.createTemp('vault_scan');
    final v = Vault(path: dir.path);
    await v.createNote(title: 'A', body: 'a');
    await Future.delayed(const Duration(milliseconds: 10));
    await v.createNote(title: 'B', body: 'b');
    final notes = await v.scan();
    expect(notes.first.title, 'B');
  });
}
