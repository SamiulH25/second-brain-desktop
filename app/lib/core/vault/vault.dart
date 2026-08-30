import 'dart:async';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'package:ulid/ulid.dart';
import 'package:watcher/watcher.dart';

import '../ocr/ocr.dart';
class VaultNote {
  final String id;
  final String title;
  final String path; // relative to vault root
  final String body; // markdown without frontmatter
  final Map<String, dynamic> frontmatter;
  final List<String> links; // wikilink targets
  final List<String> tags;
  final String raw; // full file content

  VaultNote(
      {required this.id,
      required this.title,
      required this.path,
      required this.body,
      required this.frontmatter,
      required this.links,
      required this.tags,
      required this.raw});

  bool get isHandwritten =>
      frontmatter['source'] is Map &&
      (frontmatter['source']['type'] == 'handwritten');

  String get ocrStatus {
    final src = frontmatter['source'];
    if (src is Map) return src['ocrStatus']?.toString() ?? OcrStatus.pending;
    return OcrStatus.pending;
  }

  List<String> get assetRefs {
    final src = frontmatter['source'];
    if (src is Map && src['assetRefs'] is List) {
      return List<String>.from((src['assetRefs'] as List).map((e) => e.toString()));
    }
    return [];
  }
}

extension VaultNoteOcr on VaultNote {}

class AssetFile {
  final String relPath; // assets/...
  final String name;
  final int bytes;
  final DateTime modified;
  final bool isImage;
  final bool isPdf;
  AssetFile(
      {required this.relPath,
      required this.name,
      required this.bytes,
      required this.modified,
      required this.isImage,
      required this.isPdf});
}

class Vault {
  final String path; // absolute
  Vault({required this.path});

  String get notesRoot => p.join(path, 'notes');
  String get assetsRoot => p.join(path, 'assets');

  Future<List<VaultNote>> scan() async {
    final dir = Directory(notesRoot);
    if (!await dir.exists()) return [];
    final files = await dir
        .list(recursive: true)
        .where((e) => e is File && e.path.endsWith('.md'))
        .cast<File>()
        .toList();
    final notes = <VaultNote>[];
    for (final f in files) {
      try {
        final raw = await f.readAsString();
        final note = _parse(raw, p.relative(f.path, from: path));
        notes.add(note);
      } catch (_) {}
    }
    notes.sort((a, b) {
      final at = a.frontmatter['updated']?.toString() ??
          a.frontmatter['created']?.toString() ??
          '';
      final bt = b.frontmatter['updated']?.toString() ??
          b.frontmatter['created']?.toString() ??
          '';
      return bt.compareTo(at);
    });
    return notes;
  }

  Future<VaultNote?> read(String relPath) async {
    final file = File(p.join(path, relPath));
    if (!await file.exists()) return null;
    final raw = await file.readAsString();
    return _parse(raw, relPath);
  }

  Future<void> write(String relPath, String fullContent) async {
    final file = File(p.join(path, relPath));
    await file.parent.create(recursive: true);
    await file.writeAsString(fullContent);
  }

  /// Create a new typed or handwritten note; returns relPath
  Future<String> createNote(
      {required String title,
      String body = '',
      List<String> tags = const [],
      Map<String, dynamic>? source}) async {
    final id = Ulid().toString();
    final effectiveSource = source ?? const {'type': 'typed'};
    final now = DateTime.now().toUtc().toIso8601String();
    final safeTitle = title
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final filename =
        '${safeTitle.isEmpty ? id.toLowerCase() : '${safeTitle.substring(0, safeTitle.length.clamp(0, 40))}-${id.toLowerCase().substring(0, 6)}'}.md';
    final relPath = p.join('notes', '_inbox', filename);
    final fm = {
      'id': id,
      'title': title,
      'tags': tags,
      'created': now,
      'updated': now,
      'source': effectiveSource,
    };
    final content = _buildContent(fm, body.isEmpty ? '# $title\n\n' : body);
    await write(relPath, content);
    return relPath;
  }

  Future<void> deleteNote(String relPath) async {
    final file = File(p.join(path, relPath));
    if (await file.exists()) await file.delete();
  }

  /// Update existing note preserving frontmatter fields not overridden
  Future<void> updateNote(VaultNote note,
      {String? newTitle,
      String? newBody,
      List<String>? newTags,
      Map<String, dynamic>? newSource}) async {
    final existing = await read(note.path);
    final fm =
        Map<String, dynamic>.from(existing?.frontmatter ?? note.frontmatter);
    if (newTitle != null) fm['title'] = newTitle;
    if (newTags != null) fm['tags'] = newTags;
    if (newSource != null) fm['source'] = newSource;
    fm['updated'] = DateTime.now().toUtc().toIso8601String();
    fm['id'] = note.id; // never change
    final body = newBody ?? note.body;
    final content = _buildContent(fm, body);
    await write(note.path, content);
  }

  Future<String> copyAsset(String sourceAbsolutePath) async {
    final now = DateTime.now();
    final ext = p.extension(sourceAbsolutePath).toLowerCase();
    final dir = p.join(
        assetsRoot,
        now.year.toString(),
        now.month.toString().padLeft(2, '0'),
        now.day.toString().padLeft(2, '0'));
    await Directory(dir).create(recursive: true);
    final name = '${Ulid().toString().toLowerCase()}$ext';
    final dest = p.join(dir, name);
    await File(sourceAbsolutePath).copy(dest);
    return p.relative(dest, from: path);
  }

  Future<List<AssetFile>> scanAssets() async {
    final dir = Directory(assetsRoot);
    if (!await dir.exists()) return [];
    final files = await dir
        .list(recursive: true)
        .where((e) => e is File)
        .cast<File>()
        .toList();
    final out = <AssetFile>[];
    for (final f in files) {
      final stat = await f.stat();
      final rel = p.relative(f.path, from: path);
      final ext = p.extension(rel).toLowerCase();
      out.add(AssetFile(
        relPath: rel,
        name: p.basename(rel),
        bytes: stat.size,
        modified: stat.modified,
        isImage:
            ['.jpg', '.jpeg', '.png', '.heic', '.webp', '.gif'].contains(ext),
        isPdf: ext == '.pdf',
      ));
    }
    out.sort((a, b) => b.modified.compareTo(a.modified));
    return out;
  }

  Future<List<AssetFile>> findOrphans(List<VaultNote> notes) async {
    final assets = await scanAssets();
    final referenced = <String>{};
    for (final n in notes) {
      for (final m
          in RegExp(r'assets\/[^\s\)\"\]]+').allMatches(n.raw + n.body)) {
        referenced.add(m.group(0)!);
      }
      final src = n.frontmatter['source'];
      if (src is Map && src['assetRefs'] is List) {
        for (final r in src['assetRefs']) {
          referenced.add(r.toString());
        }
      }
      if (n.frontmatter['attachments'] is List) {
        for (final r in n.frontmatter['attachments']) {
          referenced.add(r.toString());
        }
      }
    }
    return assets.where((a) => !referenced.contains(a.relPath)).toList();
  }

  Stream<List<VaultNote>> watchNotes() {
    final ctrl = StreamController<List<VaultNote>>();
    Directory(notesRoot).create(recursive: true).then((_) {}, onError: (_) {});
    try {
      final watcher = DirectoryWatcher(notesRoot);
      scan().then((v) => ctrl.add(v), onError: (_) => ctrl.add([]));
      watcher.events.listen((_) async {
        await Future.delayed(const Duration(milliseconds: 250));
        try {
          ctrl.add(await scan());
        } catch (_) {
          ctrl.add([]);
        }
      }, onError: (_) {});
    } catch (_) {
      scan().then((v) => ctrl.add(v), onError: (_) => ctrl.add([]));
    }
    return ctrl.stream;
  }

  // --- OCR sidecar I/O ---
  String sidecarPath(String assetRel) => p.join(path, '$assetRel.ocr.json');

  Future<OcrSidecar?> readOcrSidecar(String assetRel) async {
    final f = File(sidecarPath(assetRel));
    if (!await f.exists()) return null;
    try {
      final raw = await f.readAsString();
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return OcrSidecar.fromJson(j);
    } catch (_) {
      return null;
    }
  }

  Future<void> writeOcrSidecar(OcrSidecar sidecar) async {
    final f = File(sidecarPath(sidecar.assetRel));
    await f.parent.create(recursive: true);
    await f.writeAsString(jsonEncode(sidecar.toJson()));
  }

  Future<void> deleteOcrSidecar(String assetRel) async {
    final f = File(sidecarPath(assetRel));
    if (await f.exists()) await f.delete();
  }

  Future<Map<String, OcrSidecar>> readOcrSidecarsForNote(VaultNote note) async {
    final out = <String, OcrSidecar>{};
    for (final rel in note.assetRefs) {
      final sc = await readOcrSidecar(rel);
      if (sc != null) out[rel] = sc;
    }
    // also catch inline ![ [assets/...]] refs not in frontmatter
    final inline = RegExp(r'assets\/[^\s\)\"\]]+').allMatches(note.raw).map((m) => m.group(0)!);
    for (final rel in inline) {
      if (out.containsKey(rel)) continue;
      final sc = await readOcrSidecar(rel);
      if (sc != null) out[rel] = sc;
    }
    return out;
  }

  Future<String> ocrTextForNote(VaultNote note) async {
    final scs = await readOcrSidecarsForNote(note);
    if (scs.isEmpty) return '';
    return scs.values.map((s) => s.text).where((t) => t.trim().isNotEmpty).join('\n\n');
  }

  Future<void> updateNoteOcrStatus(VaultNote note, String assetRel, String status,
      {String? model, double? confidence}) async {
    final existing = await read(note.path);
    final fm = Map<String, dynamic>.from(existing?.frontmatter ?? note.frontmatter);
    final src = Map<String, dynamic>.from((fm['source'] as Map?) ?? {});
    src['ocrStatus'] = status;
    if (model != null) src['ocrModel'] = model;
    if (confidence != null) src['ocrConfidence'] = confidence;
    src['ocrUpdated'] = DateTime.now().toUtc().toIso8601String();
    fm['source'] = src;
    fm['updated'] = DateTime.now().toUtc().toIso8601String();
    final content = _buildContent(fm, existing?.body ?? note.body);
    await write(note.path, content);
  }

  String hash(String content) =>
      sha256.convert(utf8.encode(content)).toString().substring(0, 16);

  String _buildContent(Map<String, dynamic> fm, String body) {
    final buf = StringBuffer('---\n');
    // manual yaml-ish dump to keep order and avoid weird quoting
    void writeMap(Map m, int indent) {
      m.forEach((k, v) {
        final pad = '  ' * indent;
        if (v is String) {
          final needsQuote = v.contains(':') ||
              v.contains('#') ||
              v.contains('[') ||
              v.startsWith(' ') ||
              v.isEmpty;
          buf.writeln(
              '$pad$k: ${needsQuote ? '"${v.replaceAll('"', '\\"')}"' : v}');
        } else if (v is List) {
          buf.writeln(
              '$pad$k: [${v.map((e) => e is String ? e : e.toString()).join(', ')}]');
        } else if (v is Map) {
          buf.writeln('$pad$k:');
          writeMap(v, indent + 1);
        } else if (v == null) {
          buf.writeln('$pad$k: null');
        } else {
          buf.writeln('$pad$k: $v');
        }
      });
    }

    writeMap(fm, 0);
    buf.writeln('---');
    buf.writeln();
    buf.write(body.trimRight());
    buf.writeln();
    return buf.toString();
  }

  VaultNote _parse(String raw, String relPath) {
    final fmReg = RegExp(r'^---\s*\n([\s\S]*?)\n---\s*\n([\s\S]*)$');
    final m = fmReg.firstMatch(raw);
    Map<String, dynamic> fm = {};
    String body = raw;
    String fullRaw = raw;
    if (m != null) {
      try {
        final yaml = loadYaml(m.group(1)!);
        if (yaml is YamlMap)
          fm = Map<String, dynamic>.from(
              yaml.map((k, v) => MapEntry(k.toString(), _yamlToDynamic(v))));
      } catch (_) {}
      body = m.group(2)!;
    }
    final id = fm['id']?.toString() ?? p.basenameWithoutExtension(relPath);
    final title = fm['title']?.toString() ?? id;
    final links = RegExp(r'\[\[([^\]|]+)')
        .allMatches(body)
        .map((e) => e.group(1)!.trim())
        .toList();
    final tagsBody =
        RegExp(r'#([\w-]+)').allMatches(body).map((e) => e.group(1)!).toList();
    final fmTags = (fm['tags'] is List)
        ? List<String>.from((fm['tags'] as List).map((e) => e.toString()))
        : <String>[];
    final allTags = {...tagsBody, ...fmTags}.toList();
    return VaultNote(
        id: id,
        title: title,
        path: relPath,
        body: body,
        frontmatter: fm,
        links: links,
        tags: allTags,
        raw: fullRaw);
  }

  dynamic _yamlToDynamic(dynamic v) {
    if (v is YamlMap)
      return Map<String, dynamic>.from(
          v.map((k, val) => MapEntry(k.toString(), _yamlToDynamic(val))));
    if (v is YamlList) return v.map(_yamlToDynamic).toList();
    return v;
  }
}
