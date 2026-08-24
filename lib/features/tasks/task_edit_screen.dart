import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../core/db/db_provider.dart';
import '../../core/notifications/notification_service.dart';
import 'scheduling.dart';
import 'tasks_providers.dart';

/// Create or edit a task: title, optional due date+time, remind switch,
/// and an optional linked note picked by search.
class TaskEditScreen extends ConsumerStatefulWidget {
  const TaskEditScreen({super.key, this.task});

  final Task? task;

  @override
  ConsumerState<TaskEditScreen> createState() => _TaskEditScreenState();
}

class _TaskEditScreenState extends ConsumerState<TaskEditScreen> {
  late final TextEditingController _titleCtrl;
  DateTime? _dueAt;
  bool _remind = false;
  Note? _linkedNote;

  @override
  void initState() {
    super.initState();
    final existing = widget.task;
    if (existing != null) {
      _titleCtrl = TextEditingController(text: existing.title);
      if (existing.dueAt != null) {
        _dueAt = DateTime.fromMillisecondsSinceEpoch(existing.dueAt!);
        _remind = existing.notificationId != null;
      }
    } else {
      _titleCtrl = TextEditingController();
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDueAt() async {
    final now = DateTime.now();
    var date = _dueAt ?? now;
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 10),
    );
    if (pickedDate == null || !mounted) return;
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(date),
    );
    if (!mounted) return;
    if (pickedTime == null) return;
    setState(() {
      date = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime.hour,
        pickedTime.minute,
      );
      _dueAt = date;
      if (!_remind) _remind = true;
    });
  }

  void _clearDueAt() {
    // A due date is what anchors a reminder; dropping one drops both.
    // The pending alarm itself is cancelled in _save.
    setState(() {
      _dueAt = null;
      _remind = false;
    });
  }

  int? get _oldNotificationId => widget.task?.notificationId;

  Future<void> _pickNote() async {
    final note = await showModalBottomSheet<Note>(
      context: context,
      showDragHandle: true,
      builder: (_) => const _NotePicker(),
    );
    if (note != null) setState(() => _linkedNote = note);
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;

    final db = ref.read(dbProvider);
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final dueAtMs = _dueAt?.millisecondsSinceEpoch;
    final oldNotificationId = _oldNotificationId;

    // Any pending alarm for the previous state goes away; we re-arm below
    // only when the new rule still calls for a reminder.
    if (oldNotificationId != null) {
      await notificationService.cancelTaskReminder(oldNotificationId);
    }

    late final int taskId;
    if (widget.task == null) {
      taskId = await db
          .into(db.tasks)
          .insert(
            TasksCompanion.insert(
              title: title,
              createdAt: nowMs,
              updatedAt: nowMs,
              noteId: Value(_linkedNote?.id),
              dueAt: Value(dueAtMs),
            ),
          );
    } else {
      taskId = widget.task!.id;
      await (db.update(db.tasks)..where((t) => t.id.equals(taskId))).write(
        TasksCompanion(
          title: Value(title),
          updatedAt: Value(nowMs),
          noteId: Value(_linkedNote?.id),
          dueAt: Value(dueAtMs),
        ),
      );
    }

    final next = nextReminderDate(dueAt: dueAtMs, completedAt: null);
    int? notificationId;
    if (_remind && next != null) {
      notificationId = await notificationService.scheduleTaskReminder(
        title: title,
        taskIdHint: taskId,
        dueAtMs: dueAtMs!,
      );
    }
    await (db.update(db.tasks)..where((t) => t.id.equals(taskId))).write(
      TasksCompanion(notificationId: Value(notificationId)),
    );

    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final willReschedule =
        _oldNotificationId != null && _dueAt != null && _remind;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.task == null ? 'New task' : 'Edit task'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _titleCtrl,
            autofocus: widget.task == null,
            decoration: const InputDecoration(
              labelText: 'Title',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event),
            title: Text(
              _dueAt == null
                  ? 'No due date'
                  : '${MaterialLocalizations.of(context).formatFullDate(_dueAt!)}, '
                        '${TimeOfDay.fromDateTime(_dueAt!).format(context)}',
            ),
            trailing: IconButton(
              icon: const Icon(Icons.clear),
              onPressed: _dueAt == null ? null : _clearDueAt,
            ),
            onTap: _pickDueAt,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Remind me'),
            subtitle: Text(
              willReschedule
                  ? 'Reminder rescheduled on save'
                  : 'Requires a due date',
            ),
            value: _remind,
            onChanged: _dueAt == null
                ? null
                : (value) => setState(() => _remind = value),
          ),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.note_outlined),
            title: Text(
              _linkedNote == null
                  ? 'Link to a note'
                  : 'Linked: ${_linkedNote!.title.isEmpty ? '(untitled)' : _linkedNote!.title}',
            ),
            trailing: IconButton(
              icon: const Icon(Icons.clear),
              onPressed: _linkedNote == null
                  ? null
                  : () => setState(() => _linkedNote = null),
            ),
            onTap: _pickNote,
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save),
            label: const Text('Save task'),
          ),
        ],
      ),
    );
  }
}

/// Searchable bottom-sheet picker over notes, top 20 matches.
class _NotePicker extends ConsumerStatefulWidget {
  const _NotePicker();

  @override
  ConsumerState<_NotePicker> createState() => _NotePickerState();
}

class _NotePickerState extends ConsumerState<_NotePicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final results = ref.watch(noteSuggestionsProvider(_query));
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              autofocus: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search notes',
                border: OutlineInputBorder(),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
          Flexible(
            child: results.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
              error: (e, _) => Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Could not load notes: $e'),
              ),
              data: (notes) => ListView(
                shrinkWrap: true,
                children: [
                  for (final note in notes)
                    ListTile(
                      title: Text(
                        note.title.isEmpty ? '(untitled)' : note.title,
                      ),
                      subtitle: Text(
                        note.body,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => Navigator.pop(context, note),
                    ),
                  if (notes.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('No matching notes.'),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
