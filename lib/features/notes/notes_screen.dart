import 'package:drift/drift.dart' show Variable;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../core/db/db_provider.dart';
import '../../core/ui/kit.dart';
import 'note_edit_screen.dart';
import 'note_view_screen.dart';

/// A note plus its tag names, ready for list rendering.
class NoteTileData {
  const NoteTileData({required this.note, required this.tags});

  final Note note;
  final List<String> tags;
}

/// A tag with the number of notes using it.
class TagUsage {
  const TagUsage({required this.name, required this.count});

  final String name;
  final int count;

  @override
  bool operator ==(Object other) =>
      other is TagUsage && other.name == name && other.count == count;

  @override
  int get hashCode => Object.hash(name, count);
}

/// All tags in use, most used first.
final tagsOverviewProvider = StreamProvider<List<TagUsage>>((ref) {
  final db = ref.watch(dbProvider);
  return db
      .customSelect(
        '''
    SELECT T.name AS name, COUNT(DISTINCT NT.note_id) AS uses
    FROM note_tags AS NT JOIN Tags AS T ON T.id = NT.tag_id
    GROUP BY T.id
    ORDER BY uses DESC, name COLLATE NOCASE ASC
    LIMIT 40
    ''',
        readsFrom: {db.noteTags, db.tags},
      )
      .watch()
      .map(
        (rows) => rows
            .map(
              (r) => TagUsage(
                name: r.read<String>('name'),
                count: r.read<int>('uses'),
              ),
            )
            .toList(),
      );
});

/// Notes list: empty query/tag → all notes by updatedAt DESC; otherwise an
/// FTS5 MATCH query and/or a tag filter, joined back to the notes table.
/// Each result carries the note's tag names for tile rendering.
final notesListProvider =
    StreamProvider.family<List<NoteTileData>, (String, String?)>((ref, args) {
      final (rawQuery, tagFilter) = args;
      final db = ref.watch(dbProvider);
      final q = rawQuery.trim();

      final conds = <String>[];
      final variables = <Variable>[];
      if (q.isNotEmpty) {
        conds.add(
          'N.id IN (SELECT rowid FROM NotesFts WHERE NotesFts MATCH ?)',
        );
        variables.add(Variable.withString(q));
      }
      if (tagFilter != null && tagFilter.isNotEmpty) {
        conds.add(
          'N.id IN ('
          'SELECT NT2.note_id FROM note_tags AS NT2 '
          'JOIN Tags AS T2 ON T2.id = NT2.tag_id WHERE T2.name = ?)',
        );
        variables.add(Variable.withString(tagFilter));
      }
      final where = conds.isEmpty ? '' : 'WHERE ${conds.join(' AND ')}\n';

      return db
          .customSelect(
            '''
    SELECT N.*, GROUP_CONCAT(T.name, ',') AS tag_names
    FROM Notes AS N
    LEFT JOIN note_tags AS NT ON NT.note_id = N.id
    LEFT JOIN Tags AS T ON T.id = NT.tag_id
    $where
    GROUP BY N.id
    ORDER BY N.updated_at DESC
    ''',
            variables: variables,
            readsFrom: {db.notes, db.noteTags, db.tags},
          )
          .watch()
          .map(
            (rows) => rows.map((row) {
              final names = row.readNullable<String>('tag_names') ?? '';
              return NoteTileData(
                note: db.noteFromRow(row),
                tags: [if (names.isNotEmpty) ...names.split(',')],
              );
            }).toList(),
          );
    });

/// Searchable list of all notes with tag filtering.
class NotesScreen extends ConsumerStatefulWidget {
  const NotesScreen({super.key});

  @override
  ConsumerState<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends ConsumerState<NotesScreen> {
  final _searchCtrl = TextEditingController();
  String? _activeTag;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  /// Deletes immediately and offers UNDO for a few seconds — faster than a
  /// confirm dialog and nothing is lost while the snackbar is up.
  Future<void> _deleteWithUndo(NoteTileData item) async {
    final db = ref.read(dbProvider);
    final messenger = ScaffoldMessenger.of(context);
    final links = await (db.select(
      db.noteTags,
    )..where((t) => t.noteId.equals(item.note.id))).get();

    await (db.delete(db.notes)..where((n) => n.id.equals(item.note.id))).go();

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        content: Text(
          'Deleted “${item.note.title.isEmpty ? '(untitled)' : item.note.title}”',
        ),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () async {
            await db.into(db.notes).insert(item.note.toCompanion(true));
            await db.batch((b) {
              b.insertAll(db.noteTags, [
                for (final tagId in links.map((l) => l.tagId))
                  NoteTagsCompanion.insert(noteId: item.note.id, tagId: tagId),
              ]);
            });
          },
        ),
      ),
    );
  }

  void _clearSearch() {
    _searchCtrl.clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchCtrl.text;
    final results = ref.watch(notesListProvider((query, _activeTag)));
    final tagsAsync = ref.watch(tagsOverviewProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Notes')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Search full text…',
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                suffixIcon: query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: _clearSearch,
                      ),
              ),
            ),
          ),
          tagsAsync.maybeWhen(
            data: (usages) => usages.isEmpty
                ? const SizedBox.shrink()
                : SizedBox(
                    height: 48,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: const Text('All'),
                            selected: _activeTag == null,
                            onSelected: (_) =>
                                setState(() => _activeTag = null),
                          ),
                        ),
                        for (final usage in usages)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text('#${usage.name} · ${usage.count}'),
                              selected: _activeTag == usage.name,
                              onSelected: (_) => setState(
                                () => _activeTag = _activeTag == usage.name
                                    ? null
                                    : usage.name,
                              ),
                            ),
                          ),
                        const SizedBox(width: 8),
                      ],
                    ),
                  ),
            orElse: () => const SizedBox.shrink(),
          ),
          Expanded(
            child: results.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) =>
                  const Center(child: Text('Invalid search query.')),
              data: (items) {
                if (items.isEmpty) {
                  return Center(
                    child: Text(
                      query.isEmpty && _activeTag == null
                          ? 'No notes yet.'
                          : 'No matches.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  );
                }
                return ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (context, i) {
                    final item = items[i];
                    return ListTile(
                      title: Text(
                        item.note.title.isEmpty
                            ? '(untitled)'
                            : item.note.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(height: 2),
                          Text(
                            '${timeAgo(DateTime.fromMillisecondsSinceEpoch(item.note.updatedAt))} · ${_snippet(item.note.body)}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (item.tags.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 2,
                                children: [
                                  for (final tag in item.tags.take(3))
                                    _MiniTag(tag),
                                  if (item.tags.length > 3)
                                    _MiniTag('+${item.tags.length - 3}'),
                                ],
                              ),
                            ),
                        ],
                      ),
                      isThreeLine: item.tags.isNotEmpty,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => NoteViewScreen(noteId: item.note.id),
                        ),
                      ),
                      onLongPress: () => _deleteWithUndo(item),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const NoteEditScreen()),
        ),
        icon: const Icon(Icons.note_add_outlined),
        label: const Text('New note'),
      ),
    );
  }

  static String _snippet(String body) {
    final oneLine = body.replaceAll('\n', ' ').trim();
    if (oneLine.isEmpty) return '(empty)';
    return oneLine.length <= 120 ? oneLine : '${oneLine.substring(0, 120)}…';
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '#$label',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: Theme.of(context).colorScheme.onSecondaryContainer,
        ),
      ),
    );
  }
}
