import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import '../vault/vault.dart';
import 'app_db.dart';
import 'blake.dart';

/// Bridges filesystem vault ↔ drift DB. Vault remains truth; DB is derived index for FTS/edges.
class VaultIndexer {
  final AppDb db;
  final Vault vault;
  Timer? _debounce;
  StreamSubscription? _watchSub;
  bool _indexing = false;

  VaultIndexer({required this.db, required this.vault});

  Future<void> syncFromVault({Map<String, String> ocrByPath = const {}}) async {
    if (_indexing) return;
    _indexing = true;
    try {
      final notes = await vault.scan();
      final assets = await vault.scanAssets();
      // upsert notes
      for (final n in notes) {
        final hash = blake3Hex(n.raw);
        await db.upsertNote(NotesCompanion(
          id: Value(n.id),
          path: Value(n.path),
          title: Value(n.title),
          body: Value(n.body),
          frontmatter: Value(jsonEncode(n.frontmatter)),
          hash: Value(hash),
          created: Value(n.frontmatter['created']?.toString() ?? ''),
          updated: Value(n.frontmatter['updated']?.toString() ?? ''),
        ));
        // edges: wikilinks + tags
        final edges = <EdgesCompanion>[];
        for (final link in n.links) {
          // resolve target id via notes title scan — best effort
          final target = notes.where((x) => x.title.toLowerCase() == link.toLowerCase() || x.id == link).firstOrNull;
          final toId = target?.id ?? link;
          edges.add(EdgesCompanion(fromId: Value(n.id), toId: Value(toId), kind: Value('wikilink'), label: Value(link)));
        }
        for (final tag in n.tags) {
          edges.add(EdgesCompanion(fromId: Value(n.id), toId: Value('tag:$tag'), kind: Value('tag'), label: Value(tag)));
        }
        await db.replaceEdges(n.id, edges);
      }
      // delete stale notes no longer on disk
      final dbNotes = await db.allNotes();
      final diskPaths = {for (final n in notes) n.path};
      for (final dn in dbNotes) {
        if (!diskPaths.contains(dn.path)) {
          await db.deleteNoteById(dn.id);
        }
      }
      // assets
      for (final a in assets) {
        // hash not computed for assets here to avoid large I/O — leave empty
        await db.upsertAsset(AssetsCompanion(
          id: Value(a.relPath),
          path: Value(a.relPath),
          hash: Value(''),
          mime: Value(a.isImage ? 'image' : a.isPdf ? 'application/pdf' : null),
          bytes: Value(a.bytes),
          modified: Value(a.modified.toIso8601String()),
        ));
      }
      // rebuild FTS
      final allDbNotes = await db.allNotes();
      await db.rebuildFts(allDbNotes, ocrByPath);
    } finally {
      _indexing = false;
    }
  }

  Future<void> startWatching({Map<String, String> Function()? ocrByPath}) async {
    await _watchSub?.cancel();
    _debounce?.cancel();
    _watchSub = vault.watchNotes().listen((_) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 350), () {
        syncFromVault(ocrByPath: ocrByPath?.call() ?? const {});
      });
    });
  }

  Future<void> stop() async {
    await _watchSub?.cancel();
    _debounce?.cancel();
  }

  Stream<List<Note>> watchNotes() => db.watchAllNotes();
  Future<List<Note>> search(String q) => db.searchFts(q);
}
