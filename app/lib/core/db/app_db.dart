import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3_flutter_libs/sqlite3_flutter_libs.dart';

part 'app_db.g.dart';

class Notes extends Table {
  TextColumn get id => text()();
  TextColumn get path => text().customConstraint('UNIQUE NOT NULL')();
  TextColumn get title => text()();
  TextColumn get body => text()();
  TextColumn get frontmatter => text()(); // JSON string
  TextColumn get hash => text()();
  TextColumn get created => text()();
  TextColumn get updated => text()();
  TextColumn get deletedAt => text().nullable()();
  @override
  Set<Column> get primaryKey => {id};
}
class Assets extends Table {
  TextColumn get id => text()();
  TextColumn get path => text().customConstraint('UNIQUE NOT NULL')();
  TextColumn get hash => text()();
  TextColumn get mime => text().nullable()();
  IntColumn get width => integer().nullable()();
  IntColumn get height => integer().nullable()();
  IntColumn get bytes => integer().nullable()();
  TextColumn get noteId => text().nullable().customConstraint('REFERENCES notes(id)')();
  TextColumn get modified => text().nullable()();
  @override
  Set<Column> get primaryKey => {id};
}

class Edges extends Table {
  @ReferenceName('outgoingEdges')
  TextColumn get fromId => text().customConstraint('REFERENCES notes(id) ON DELETE CASCADE NOT NULL')();
  @ReferenceName('incomingEdges')
  TextColumn get toId => text().customConstraint('REFERENCES notes(id) ON DELETE CASCADE NOT NULL')();
  TextColumn get kind => text()(); // wikilink | tag | manual
  TextColumn get label => text().nullable()();
  @override
  Set<Column> get primaryKey => {fromId, toId, kind};
}

class Handwritings extends Table {
  TextColumn get assetPath => text().customConstraint('UNIQUE NOT NULL')();
  TextColumn get ocrText => text()();
  TextColumn get boxesJson => text().nullable()();
  TextColumn get status => text()();
  TextColumn get model => text().nullable()();
  RealColumn get confidence => real().nullable()();
  @override
  Set<Column> get primaryKey => {assetPath};
}

class SyncLogs extends Table {
  IntColumn get seq => integer().autoIncrement()();
  TextColumn get deviceId => text().nullable()();
  TextColumn get entity => text()(); // note | asset
  TextColumn get entityId => text()();
  TextColumn get op => text()(); // upsert | delete
  TextColumn get hash => text().nullable()();
  TextColumn get ts => text()();
  TextColumn get body => text().nullable()(); // JSON envelope
}

/// FTS5 virtual table for fast search across title/body/tags/ocr
class FtsNotes extends Table {
  TextColumn get title => text()();
  TextColumn get body => text()();
  TextColumn get tags => text()();
  TextColumn get ocr => text()();
  TextColumn get path => text()();
  // tell drift this is an FTS5 table
  @override
  bool get isVirtual => true;
  @override
  String get moduleAndArgs => 'fts5(title, body, tags, ocr, path)';
}

@DriftDatabase(tables: [Notes, Assets, Edges, Handwritings, SyncLogs, FtsNotes])
class AppDb extends _$AppDb {
  AppDb() : super(_openConnection());

  AppDb.forTesting(QueryExecutor e) : super(e);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
          // FTS triggers are created via custom statements if needed
        },
        onUpgrade: (m, from, to) async {},
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
          await customStatement('PRAGMA journal_mode = WAL');
        },
      );

  // -- Notes helpers --
  Future<List<Note>> allNotes() => select(notes).get();
  Future<Note?> noteById(String id) => (select(notes)..where((t) => t.id.equals(id))).getSingleOrNull();
  Future<Note?> noteByPath(String path) => (select(notes)..where((t) => t.path.equals(path))).getSingleOrNull();

  Stream<List<Note>> watchAllNotes() => select(notes).watch();

  Future<void> upsertNote(NotesCompanion data) => into(notes).insertOnConflictUpdate(data);

  Future<int> deleteNoteById(String id) => (delete(notes)..where((t) => t.id.equals(id))).go();

  // -- FTS --
  Future<List<Note>> searchFts(String query, {int limit = 50}) async {
    if (query.trim().isEmpty) return allNotes();
    final q = query.replaceAll('"', '""').trim();
    try {
      final rows = await customSelect(
        'SELECT path FROM fts_notes WHERE fts_notes MATCH ? LIMIT ?',
        variables: [Variable.withString('"$q"*'), Variable.withInt(limit)],
        readsFrom: {ftsNotes},
      ).get();
      final paths = rows.map((r) => r.data['path'] as String).toList();
      if (paths.isEmpty) return [];
      final notesRes = await (select(notes)..where((t) => t.path.isIn(paths))).get();
      final map = {for (final n in notesRes) n.path: n};
      return [for (final p in paths) if (map.containsKey(p)) map[p]!];
    } catch (_) {
      // fallback to LIKE if FTS5 not available (e.g., test sqlite without FTS)
      final all = await allNotes();
      final lower = q.toLowerCase();
      return all.where((n) => n.title.toLowerCase().contains(lower) || n.body.toLowerCase().contains(lower)).take(limit).toList();
    }
  }

  Future<void> rebuildFts(List<Note> all, Map<String, String> ocrByPath) async {
    await batch((b) {
      b.deleteWhere(ftsNotes, (_) => const Constant(true));
      for (final n in all) {
        // tags are inside frontmatter JSON; extract via LIKE would be slow, so parse minimal
        final fm = n.frontmatter;
        // Extract tags array via substring search: '"tags":'
        String tags = '';
        try {
          final m = RegExp(r'"tags"\s*:\s*\[([^\]]*)\]').firstMatch(fm);
          if (m != null) tags = m.group(1)!.replaceAll('"', '').replaceAll("'", '');
        } catch (_) {}
        final ocr = ocrByPath[n.path] ?? '';
        b.insert(
          ftsNotes,
          FtsNotesCompanion.insert(title: n.title, body: n.body, tags: tags, ocr: ocr, path: n.path),
        );
      }
    });
  }

  // -- Assets --
  Future<void> upsertAsset(AssetsCompanion a) => into(assets).insertOnConflictUpdate(a);
  Future<List<Asset>> allAssets() => select(assets).get();
  Stream<List<Asset>> watchAssets() => select(assets).watch();

  // -- Edges --
  Future<void> replaceEdges(String fromId, List<EdgesCompanion> newEdges) async {
    await transaction(() async {
      await (delete(edges)..where((t) => t.fromId.equals(fromId))).go();
      for (final e in newEdges) {
        await into(edges).insert(e, mode: InsertMode.insertOrReplace);
      }
    });
  }

  Future<List<Edge>> edgesFor(String id) => (select(edges)..where((t) => t.fromId.equals(id))).get();
  Future<List<Edge>> backlinksFor(String id) => (select(edges)..where((t) => t.toId.equals(id))).get();

  // -- Handwriting --
  Future<void> upsertHandwriting(HandwritingsCompanion h) => into(handwritings).insertOnConflictUpdate(h);
  Future<Handwriting?> handwritingByAsset(String assetPath) =>
      (select(handwritings)..where((t) => t.assetPath.equals(assetPath))).getSingleOrNull();
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    // Apply sqlite3_flutter_libs for Android/Linux desktop
    try {
      await applyWorkaroundToOpenSqlite3OnOldAndroidVersions();
    } catch (_) {}
    final dir = await getApplicationSupportDirectory();
    final file = File(p.join(dir.path, 'secondbrain.db'));
    return NativeDatabase.createInBackground(file, logStatements: false);
  });
}

// Fallback for tests / vault-path mode where we want DB next to vault
LazyDatabase openVaultDb(String vaultPath) {
  return LazyDatabase(() async {
    try {
      await applyWorkaroundToOpenSqlite3OnOldAndroidVersions();
    } catch (_) {}
    final file = File(p.join(vaultPath, '.secondbrain', 'db.sqlite'));
    await file.parent.create(recursive: true);
    return NativeDatabase.createInBackground(file);
  });
}
