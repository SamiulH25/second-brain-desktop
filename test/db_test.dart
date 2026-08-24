import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_productivity_app/core/db/database.dart';
import 'package:mobile_productivity_app/features/notes/hashtags.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<int> insertNote({String title = '', String body = ''}) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return db
        .into(db.notes)
        .insert(
          NotesCompanion.insert(
            title: Value(title),
            body: Value(body),
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  Future<Note?> noteById(int id) =>
      (db.select(db.notes)..where((n) => n.id.equals(id))).getSingleOrNull();

  Future<List<Tag>> tagsOf(int noteId) => db.tagsForNote(noteId);

  test('note roundtrip: insert, read back, update timestamps bump', () async {
    final id = await insertNote(title: 'T1', body: 'B1');
    var note = await noteById(id);
    expect(note, isNotNull);
    expect(note!.title, 'T1');

    final before = note.updatedAt;
    await Future.delayed(const Duration(milliseconds: 5));
    await (db.update(db.notes)..where((n) => n.id.equals(id))).write(
      NotesCompanion(
        body: const Value('updated'),
        updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
    note = await noteById(id);
    expect(note!.body, 'updated');
    expect(note.updatedAt, greaterThan(before));
  });

  test(
    'saving "#a #B" yields two case-insensitive tags; re-save replaces',
    () async {
      final id = await insertNote(body: '#a #B');
      await db.replaceNoteTags(id, extractHashtags('#a #B'));

      final tags = await tagsOf(id);
      expect(tags.map((t) => t.name.toLowerCase()).toSet(), {'a', 'b'});
      expect(tags.length, 2, reason: 'a and B must dedupe case-insensitively');

      // Re-saving replaces the previous tag set entirely.
      await db.replaceNoteTags(id, extractHashtags('#c'));
      expect((await tagsOf(id)).map((t) => t.name), ['c']);

      // Tags table itself holds exactly a, b, c (no duplicate casing rows).
      expect(await db.select(db.tags).get().then((r) => r.length), 3);
    },
  );

  test('FTS index finds words added by later updates', () async {
    final id = await insertNote(body: 'first draft');
    expect(await db.searchNoteIds('draft'), [id]);
    expect(await db.searchNoteIds('laterword'), isEmpty);

    await (db.update(db.notes)..where((n) => n.id.equals(id))).write(
      NotesCompanion(body: const Value('now contains laterword too')),
    );
    expect(await db.searchNoteIds('laterword'), [
      id,
    ], reason: 'UPDATE trigger must keep FTS in sync');

    await (db.delete(db.notes)..where((n) => n.id.equals(id))).go();
    expect(
      await db.searchNoteIds('laterword'),
      isEmpty,
      reason: 'DELETE trigger must remove FTS rows',
    );
  });

  test(
    'deleting a note cascades tag links and nulls task references',
    () async {
      final noteId = await insertNote(title: 'parent', body: '#tagged');
      await db.replaceNoteTags(noteId, ['tagged']);
      final now = DateTime.now().millisecondsSinceEpoch;
      final taskId = await db
          .into(db.tasks)
          .insert(
            TasksCompanion.insert(
              title: 'linked task',
              createdAt: now,
              updatedAt: now,
              noteId: Value(noteId),
            ),
          );

      expect(await tagsOf(noteId), isNotEmpty);

      await (db.delete(db.notes)..where((n) => n.id.equals(noteId))).go();

      expect(await noteById(noteId), isNull);
      expect(
        await tagsOf(noteId),
        isEmpty,
        reason: 'NoteTags must cascade-delete',
      );

      final links = await db.select(db.noteTags).get();
      expect(links, isEmpty);

      final task = await (db.select(
        db.tasks,
      )..where((t) => t.id.equals(taskId))).getSingle();
      expect(task.noteId, isNull, reason: 'Tasks.noteId must be SET NULL');
      expect(task.title, 'linked task', reason: 'task row itself survives');
    },
  );
}
