import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:markdown_widget/markdown_widget.dart';

import '../../core/db/database.dart';
import '../../core/db/db_provider.dart';
import 'note_view_screen.dart';
import 'wiki_links.dart';

/// Renders note [body] as markdown, rewriting `[[Title]]` wiki links into
/// tappable links that open the referenced note.
class MarkdownViewer extends ConsumerWidget {
  const MarkdownViewer({super.key, required this.body});

  final String body;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(dbProvider);
    return MarkdownBlock(
      data: renderWikiLinks(body),
      config: MarkdownConfig(
        configs: [LinkConfig(onTap: (url) => handleLinkTap(context, db, url))],
      ),
    );
  }
}

/// Handles a tap on a rendered markdown link.
///
/// `wikilink://` targets navigate to the referenced note; unknown titles show
/// a snackbar. Other schemes are ignored in v1 (no external browser
/// dependency).
Future<void> handleLinkTap(
  BuildContext context,
  AppDatabase db,
  String url,
) async {
  final title = wikiTitleFromUrl(url);
  if (title == null) return;
  final note = await db.noteByTitle(title);
  if (!context.mounted) return;
  if (note == null) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text("No note titled '$title'")));
    return;
  }
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => NoteViewScreen(noteId: note.id)),
  );
}
