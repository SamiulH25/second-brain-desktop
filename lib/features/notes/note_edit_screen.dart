import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../core/db/db_provider.dart';
import 'hashtags.dart';

/// Full-screen plain-text note editor with 500 ms debounced autosave and a
/// live preview of the hashtags the body will produce.
class NoteEditScreen extends ConsumerStatefulWidget {
  const NoteEditScreen({super.key, this.noteId});

  /// Existing note to edit, or null to create a new one on first change.
  final int? noteId;

  @override
  ConsumerState<NoteEditScreen> createState() => _NoteEditScreenState();
}

class _NoteEditScreenState extends ConsumerState<NoteEditScreen> {
  late final AppDatabase _db;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _bodyCtrl;
  Timer? _debounce;
  int? _noteId;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _db = ref.read(dbProvider);
    _titleCtrl = TextEditingController();
    _bodyCtrl = TextEditingController();
    _noteId = widget.noteId;
    if (_noteId != null) {
      (_db.select(
        _db.notes,
      )..where((n) => n.id.equals(_noteId!))).getSingleOrNull().then((note) {
        if (note == null || !mounted) return;
        _titleCtrl.text = note.title;
        _bodyCtrl.text = note.body;
        setState(() => _loaded = true);
      });
    } else {
      _loaded = true;
    }
  }

  @override
  void dispose() {
    _flushSave();
    _debounce?.cancel();
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  void _onChanged() {
    setState(() {}); // refresh live tag chips
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), _saveNow);
  }

  /// Cancel any pending debounce and persist immediately. Called when leaving
  /// the screen so nothing typed is lost.
  void _flushSave() {
    _debounce?.cancel();
    if (_loaded) _saveNow();
  }

  /// Concurrent callers (debounce timer, pop flush, dispose flush) share a
  /// single in-flight save so the insert branch can't run twice and create
  /// duplicate rows.
  Future<void>? _inFlight;

  Future<void> _saveNow() {
    return _inFlight ??= _doSave().whenComplete(() => _inFlight = null);
  }

  Future<void> _doSave() async {
    final title = _titleCtrl.text;
    final body = _bodyCtrl.text;
    final now = DateTime.now().millisecondsSinceEpoch;
    int id;
    if (_noteId == null) {
      // Don't create rows for untouched editors.
      if (title.isEmpty && body.isEmpty) return;
      id = await _db
          .into(_db.notes)
          .insert(
            NotesCompanion.insert(
              title: Value(title),
              body: Value(body),
              createdAt: now,
              updatedAt: now,
            ),
          );
      _noteId = id;
    } else {
      id = _noteId!;
      await (_db.update(_db.notes)..where((n) => n.id.equals(id))).write(
        NotesCompanion(
          title: Value(title),
          body: Value(body),
          updatedAt: Value(now),
        ),
      );
    }
    await _db.replaceNoteTags(id, extractHashtags(body));
  }

  @override
  Widget build(BuildContext context) {
    final tags = extractHashtags(_bodyCtrl.text);
    return PopScope(
      // Popping stays allowed; we just persist synchronously on the way out.
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _flushSave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.noteId == null ? 'New note' : 'Edit note'),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: TextField(
                controller: _titleCtrl,
                onChanged: (_) => _onChanged(),
                style: Theme.of(context).textTheme.titleLarge,
                decoration: const InputDecoration(
                  hintText: 'Title',
                  border: InputBorder.none,
                ),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _bodyCtrl,
                  onChanged: (_) => _onChanged(),
                  maxLines: null,
                  expands: true,
                  textAlignVertical: TextAlignVertical.top,
                  keyboardType: TextInputType.multiline,
                  style: const TextStyle(fontFamily: 'monospace', height: 1.4),
                  decoration: const InputDecoration(
                    hintText: 'Write in markdown… #tags and [[wiki links]]',
                    border: InputBorder.none,
                  ),
                ),
              ),
            ),
            _MarkdownToolbar(controller: _bodyCtrl, onChanged: _onChanged),
            if (tags.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final tag in tags)
                        Chip(
                          label: Text('#$tag'),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Selection-aware formatting toolbar for the note editor.
class _MarkdownToolbar extends StatelessWidget {
  const _MarkdownToolbar({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final VoidCallback onChanged;

  void _insertAround(String before, String after) {
    final text = controller.text;
    var start = controller.selection.start;
    var end = controller.selection.end;
    if (start < 0 || end < 0) {
      start = end = text.length;
    }
    final selected = text.substring(start, end);
    final replacement = '$before$selected$after';
    controller.value = TextEditingValue(
      text: text.replaceRange(start, end, replacement),
      selection: TextSelection.collapsed(
        offset: start + before.length + selected.length,
      ),
    );
    onChanged();
  }

  void _insertToken(String token) => _insertAround(token, '');

  @override
  Widget build(BuildContext context) {
    final words = controller.text
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Divider(height: 1),
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Bold',
                      icon: const Icon(Icons.format_bold),
                      onPressed: () => _insertAround('**', '**'),
                    ),
                    IconButton(
                      tooltip: 'Italic',
                      icon: const Icon(Icons.format_italic),
                      onPressed: () => _insertAround('*', '*'),
                    ),
                    IconButton(
                      tooltip: 'Inline code',
                      icon: const Icon(Icons.code),
                      onPressed: () => _insertAround('`', '`'),
                    ),
                    IconButton(
                      tooltip: 'Wiki link',
                      icon: const Icon(Icons.link),
                      onPressed: () => _insertAround('[[', ']]'),
                    ),
                    IconButton(
                      tooltip: 'Hashtag',
                      icon: const Icon(Icons.tag),
                      onPressed: () => _insertToken('#'),
                    ),
                    IconButton(
                      tooltip: 'Checklist item',
                      icon: const Icon(Icons.checklist),
                      onPressed: () => _insertToken('- [ ] '),
                    ),
                    IconButton(
                      tooltip: 'Heading',
                      icon: const Icon(Icons.title),
                      onPressed: () => _insertToken('## '),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text(
                '$words words',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
