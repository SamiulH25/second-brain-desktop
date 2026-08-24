import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../core/db/db_provider.dart';
import 'markdown_viewer.dart';
import 'note_edit_screen.dart';

/// Live stream of a single note by id (null once deleted).
final noteByIdProvider = StreamProvider.family<Note?, int>((ref, id) {
  final db = ref.watch(dbProvider);
  return (db.select(
    db.notes,
  )..where((n) => n.id.equals(id))).watchSingleOrNull();
});

/// Live feed of notes whose body contains a `[[title]]` link to this note's
/// title. Args are (this note id, this note title).
final backlinksProvider = StreamProvider.family<List<Note>, (int, String)>((
  ref,
  args,
) {
  final (noteId, title) = args;
  final db = ref.watch(dbProvider);
  return db.watchNotesLinkingTo(title, excludeId: noteId);
});

/// Read-only rendering of a note with its backlinks.
class NoteViewScreen extends ConsumerWidget {
  const NoteViewScreen({super.key, required this.noteId});

  final int noteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final note = ref.watch(noteByIdProvider(noteId)).valueOrNull;

    return Scaffold(
      appBar: AppBar(
        title: Text(note == null || note.title.isEmpty ? 'Note' : note.title),
        actions: [
          if (note != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => NoteEditScreen(noteId: note.id),
                ),
              ),
            ),
        ],
      ),
      body: note == null
          ? const Center(child: Text('This note no longer exists.'))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MarkdownViewer(body: note.body),
                  const SizedBox(height: 24),
                  Text(
                    'Backlinks',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  _Backlinks(note: note),
                ],
              ),
            ),
    );
  }
}

class _Backlinks extends ConsumerWidget {
  const _Backlinks({required this.note});

  final Note note;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (note.title.trim().isEmpty) {
      // Unnamed notes cannot be linked to; skip the lookup entirely.
      return const SizedBox.shrink();
    }
    final state = ref.watch(backlinksProvider((note.id, note.title)));
    return state.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => const Text('Could not load backlinks.'),
      data: (links) {
        if (links.isEmpty) {
          return Text(
            'No notes link here.',
            style: Theme.of(context).textTheme.bodySmall,
          );
        }
        return Column(
          children: [
            for (final other in links)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.link),
                title: Text(other.title.isEmpty ? '(untitled)' : other.title),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => NoteViewScreen(noteId: other.id),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
