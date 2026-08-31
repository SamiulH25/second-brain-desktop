import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/core/db/app_db.dart';

void main() {
  late AppDb db;
  setUp(() {
    db = AppDb.forTesting(NativeDatabase.memory());
  });
  tearDown(() async => await db.close());

  test('upsert note + fts search', () async {
    await db.upsertNote(NotesCompanion.insert(id: 'id1', path: 'notes/a.md', title: 'Kinematics', body: 'motion in 1d', frontmatter: '{}', hash: 'h1', created: '2026-08-30', updated: '2026-08-30'));
    await db.upsertNote(NotesCompanion.insert(id: 'id2', path: 'notes/b.md', title: 'Eigenvalues', body: 'linear algebra', frontmatter: '{}', hash: 'h2', created: '2026-08-30', updated: '2026-08-30'));
    // rebuild fts
    final all = await db.allNotes();
    await db.rebuildFts(all, {});
    final res = await db.searchFts('kinematics');
    expect(res.length, 1);
    expect(res.first.title, 'Kinematics');
  });

  test('edges replace and backlinks', () async {
    await db.upsertNote(NotesCompanion.insert(id: 'a', path: 'notes/a.md', title: 'A', body: '[[B]]', frontmatter: '{}', hash: 'h', created: 'now', updated: 'now'));
    await db.upsertNote(NotesCompanion.insert(id: 'b', path: 'notes/b.md', title: 'B', body: '', frontmatter: '{}', hash: 'h', created: 'now', updated: 'now'));
    await db.replaceEdges('a', [EdgesCompanion(fromId: const Value('a'), toId: const Value('b'), kind: const Value('wikilink'), label: const Value('B'))]);
    final out = await db.edgesFor('a');
    expect(out.length, 1);
    final back = await db.backlinksFor('b');
    expect(back.length, 1);
  });
}
