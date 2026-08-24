import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/db/database.dart';
import '../../core/db/db_provider.dart';
import '../../core/notifications/notification_service.dart';
import '../notes/note_view_screen.dart';
import 'task_edit_screen.dart';
import 'tasks_providers.dart';

/// Task list grouped into Overdue / Today / Upcoming / Done sections.
class TasksScreen extends ConsumerWidget {
  const TasksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(tasksListProvider).valueOrNull ?? const <Task>[];
    final now = DateTime.now();
    final startOfToday = DateTime(
      now.year,
      now.month,
      now.day,
    ).millisecondsSinceEpoch;
    final startOfTomorrow = startOfToday + Duration.millisecondsPerDay;

    bool done(Task t) => t.completedAt != null;

    final overdue = tasks
        .where((t) => !done(t) && t.dueAt != null && t.dueAt! < startOfToday)
        .toList();
    final today =
        tasks
            .where(
              (t) =>
                  !done(t) &&
                  t.dueAt != null &&
                  t.dueAt! >= startOfToday &&
                  t.dueAt! < startOfTomorrow,
            )
            .toList()
          ..sort((a, b) => a.dueAt!.compareTo(b.dueAt!));
    // Open tasks due later than today, plus open tasks with no due date.
    final upcoming = tasks
        .where(
          (t) => !done(t) && (t.dueAt == null || t.dueAt! >= startOfTomorrow),
        )
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Tasks')),
      body: tasks.isEmpty
          ? const Center(child: Text('No tasks yet.'))
          : ListView(
              children: [
                _Section(title: 'Overdue', tasks: overdue),
                _Section(title: 'Today', tasks: today),
                _Section(title: 'Upcoming', tasks: upcoming),
                _DoneSection(tasks: tasks.where(done).toList()),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('New task'),
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const TaskEditScreen()),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.tasks});

  final String title;
  final List<Task> tasks;

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(color: Theme.of(context).colorScheme.primary),
          ),
        ),
        for (final task in tasks) _TaskTile(key: ValueKey(task.id), task: task),
      ],
    );
  }
}

class _DoneSection extends StatefulWidget {
  const _DoneSection({required this.tasks});

  final List<Task> tasks;

  @override
  State<_DoneSection> createState() => _DoneSectionState();
}

class _DoneSectionState extends State<_DoneSection> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    if (widget.tasks.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Row(
              children: [
                Text(
                  'Done',
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(color: Theme.of(context).colorScheme.primary),
                ),
                const Spacer(),
                Icon(_expanded ? Icons.expand_less : Icons.expand_more),
              ],
            ),
          ),
        ),
        if (_expanded)
          for (final task in widget.tasks)
            _TaskTile(key: ValueKey(task.id), task: task),
      ],
    );
  }
}

class _TaskTile extends ConsumerWidget {
  const _TaskTile({super.key, required this.task});

  final Task task;
  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final db = ref.read(dbProvider);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete task?'),
        content: Text('“${task.title}” and its reminder will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      if (task.notificationId != null) {
        await notificationService.cancelTaskReminder(task.notificationId!);
      }
      await (db.delete(db.tasks)..where((t) => t.id.equals(task.id))).go();
    }
  }

  void _openLinkedNote(BuildContext context) {
    final noteId = task.noteId;
    if (noteId == null) return;
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => NoteViewScreen(noteId: noteId)),
    );
  }

  String get _dueLabel {
    final due = task.dueAt;
    if (due == null) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(due);
    return DateFormat('EEE, MMM d · HH:mm').format(dt);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasNote = task.noteId != null;
    return ListTile(
      leading: Checkbox(
        value: task.completedAt != null,
        onChanged: (value) => setTaskCompleted(ref, task, done: value ?? false),
      ),
      title: Text(
        task.title,
        style: TextStyle(
          decoration: task.completedAt != null
              ? TextDecoration.lineThrough
              : TextDecoration.none,
        ),
      ),
      subtitle: _dueLabel.isEmpty
          ? (hasNote ? const Icon(Icons.link, size: 16) : null)
          : Row(
              children: [
                Text(_dueLabel),
                if (hasNote) ...[
                  const SizedBox(width: 8),
                  const Icon(Icons.link, size: 16),
                ],
              ],
            ),
      onTap: () => _openLinkedNote(context),
      onLongPress: () => _confirmDelete(context, ref),
    );
  }
}
