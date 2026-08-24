import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'tables.dart';

part 'database.g.dart';

@DriftDatabase(tables: [Notes, Tags, NoteTags, Tasks, EventCache])
class AppDatabase extends _$AppDatabase {
  AppDatabase.open() : super(_openConnection());

  /// Test constructor: pass [NativeDatabase.memory()] or a fixture executor.
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      // FTS5 index over note bodies, kept in sync with the Notes table by
      // triggers so every writer gets full-text search for free. rowid is
      // Notes.id.
      await customStatement(
        'CREATE VIRTUAL TABLE IF NOT EXISTS NotesFts USING fts5(body)',
      );
      for (final stmt in _ftsTriggers) {
        await customStatement(stmt);
      }
    },
    beforeOpen: (details) async {
      // Cascading deletes and SET NULL require foreign key enforcement,
      // which SQLite disables per connection by default.
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  static const List<String> _ftsTriggers = [
    '''
    CREATE TRIGGER IF NOT EXISTS notes_fts_ai AFTER INSERT ON Notes BEGIN
      INSERT INTO NotesFts(rowid, body) VALUES (new.id, new.body);
    END''',
    '''
    CREATE TRIGGER IF NOT EXISTS notes_fts_au AFTER UPDATE OF body ON Notes BEGIN
      DELETE FROM NotesFts WHERE rowid = old.id;
      INSERT INTO NotesFts(rowid, body) VALUES (new.id, new.body);
    END''',
    '''
    CREATE TRIGGER IF NOT EXISTS notes_fts_ad AFTER DELETE ON Notes BEGIN
      DELETE FROM NotesFts WHERE rowid = old.id;
    END''',
  ];

  /// Ids of notes whose body matches an FTS5 MATCH [query]
  /// (e.g. `errands`, `buy NEAR prep`, prefix `pre*`).
  Future<List<int>> searchNoteIds(String query) {
    return customSelect(
      'SELECT rowid FROM NotesFts WHERE NotesFts MATCH ?',
      variables: [Variable(query)],
      readsFrom: {notes},
    ).map((row) => row.read<int>('rowid')).get();
  }

  /// Most recently updated note whose title equals [title]
  /// case-insensitively, or null.
  Future<Note?> noteByTitle(String title) {
    final t = title.trim().toLowerCase();
    if (t.isEmpty) return Future.value(null);
    return (select(notes)
          ..where((n) => n.title.lower().equals(t))
          ..orderBy([(n) => OrderingTerm.desc(n.updatedAt)])
          ..limit(1))
        .get()
        .then((rows) => rows.isEmpty ? null : rows.first);
  }

  /// Live feed of notes whose body contains a `[[title]]` wiki link to
  /// [title], excluding note [excludeId] itself. LIKE wildcards inside the
  /// title are neutralized by [_escapeLike] plus the ESCAPE clause.
  Stream<List<Note>> watchNotesLinkingTo(
    String title, {
    required int excludeId,
  }) {
    final needle = '%[[${_escapeLike(title.trim())}]]%';
    return customSelect(
      '''
      SELECT * FROM Notes
      WHERE body LIKE ? ESCAPE '\\' AND id != ?
      ORDER BY updated_at DESC
      ''',
      variables: [Variable.withString(needle), Variable.withInt(excludeId)],
      readsFrom: {notes},
    ).watch().map((rows) => rows.map(noteFromRow).toList());
  }

  /// Maps a raw row (e.g. from customSelect over Notes) into a [Note].
  Note noteFromRow(QueryRow row) => Note(
    id: row.read<int>('id'),
    title: row.read<String>('title'),
    body: row.read<String>('body'),
    createdAt: row.read<int>('created_at'),
    updatedAt: row.read<int>('updated_at'),
  );

  /// Replace all tag rows for [noteId] with [names] (case-insensitively
  /// deduped; empty names dropped). Creates missing Tags rows.
  Future<void> replaceNoteTags(int noteId, Iterable<String> names) async {
    final unique = names
        .map((n) => n.trim().toLowerCase())
        .where((n) => n.isNotEmpty)
        .toSet();
    await transaction(() async {
      await (delete(noteTags)..where((t) => t.noteId.equals(noteId))).go();
      for (final name in unique) {
        // Tags.name has COLLATE NOCASE, so this matches any casing.
        final existing = await (select(
          tags,
        )..where((t) => t.name.equals(name))).getSingleOrNull();
        final tagId =
            existing?.id ??
            await into(tags).insert(TagsCompanion.insert(name: name));
        await into(noteTags)
            .insert(NoteTagsCompanion.insert(noteId: noteId, tagId: tagId));
      }
    });
  }

  /// All tags attached to [noteId], alphabetical, original casing preserved.
  Future<List<Tag>> tagsForNote(int noteId) {
    // NOTE: drift's join() returns a NEW JoinedSelectStatement — it must be
    // chained, not cascaded.
    final query = select(tags)
        .join([innerJoin(noteTags, noteTags.tagId.equalsExp(tags.id))]);
    return (query
          ..where(noteTags.noteId.equals(noteId))
          ..orderBy([OrderingTerm.asc(tags.name)]))
        .get()
        .then((rows) => rows.map((r) => r.readTable(tags)).toList());
  }

  static LazyDatabase _openConnection() {
    return LazyDatabase(() async {
      final dir = await getApplicationDocumentsDirectory();
      final file = File(p.join(dir.path, 'secondbrain.sqlite'));
      return NativeDatabase.createInBackground(file);
    });
  }
}

/// Escapes SQL LIKE wildcards so a note title matches literally.
String _escapeLike(String s) =>
    s.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');
