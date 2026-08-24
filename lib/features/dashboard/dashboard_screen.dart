import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/db/database.dart';
import '../../core/ui/kit.dart';
import '../../core/db/db_provider.dart';
import '../calendar/agenda.dart';
import '../notes/note_edit_screen.dart';
import '../notes/note_view_screen.dart';
import '../notes/notes_screen.dart' show NoteTileData, notesListProvider;
import '../settings/settings_screen.dart';
import '../tasks/tasks_providers.dart'
    show completeAgendaTask, setTaskCompleted, tasksListProvider;

final _fmtHeader = DateFormat('EEEE, MMMM d');
final _fmtTime = DateFormat('HH:mm');

/// Home tab: greeting, day progress, overdue tasks, today's merged agenda,
/// recent notes, and a quick-capture FAB.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final todayStart = startOfDay(now);
    final todayStartMs = todayStart.millisecondsSinceEpoch;
    final tomorrowStartMs = todayStart
        .add(const Duration(days: 1))
        .millisecondsSinceEpoch;

    final tasks = ref.watch(tasksListProvider).valueOrNull ?? const <Task>[];
    final overdue =
        tasks
            .where(
              (t) =>
                  t.completedAt == null &&
                  t.dueAt != null &&
                  t.dueAt! < todayStartMs,
            )
            .toList()
          ..sort((a, b) => a.dueAt!.compareTo(b.dueAt!));
    final dueToday = tasks
        .where(
          (t) =>
              t.dueAt != null &&
              t.dueAt! >= todayStartMs &&
              t.dueAt! < tomorrowStartMs,
        )
        .toList();
    final doneToday = dueToday.where((t) => t.completedAt != null).length;

    final agendaState = ref.watch(agendaProvider(todayStart));
    final agenda = agendaState.valueOrNull ?? const [];
    final recentTiles =
        (ref.watch(notesListProvider(('', null))).valueOrNull ??
                const <NoteTileData>[])
            .take(5);

    final nothingAtAll =
        agenda.isEmpty &&
        overdue.isEmpty &&
        dueToday.isEmpty &&
        recentTiles.isEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(_fmtHeader.format(now)),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text(
              _greeting(now),
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
          ),
          if (dueToday.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _DayProgressCard(done: doneToday, total: dueToday.length),
            ),
            const SizedBox(height: 4),
          ],
          if (overdue.isNotEmpty) ...[
            SectionLabel('Overdue', trailing: _CountBadge(overdue.length)),
            for (final task in overdue)
              _DashboardTaskTile(task: task, tinted: true),
          ],
          SectionLabel('Today'),
          if (agenda.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: agendaState.hasError
                  ? Text(
                      'Could not load today’s agenda.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    )
                  : Text(
                      'Nothing scheduled — a rare and beautiful thing.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
            )
          else
            for (final e in agenda)
              ListTile(
                leading: e.isTask
                    ? Checkbox(
                        value: false,
                        onChanged: (_) => completeAgendaTask(ref, e),
                      )
                    : Icon(e.allDay ? Icons.event : Icons.schedule),
                title: Text(e.title),
                trailing: TimePill(
                  e.isTask
                      ? 'Due ${_fmtTime.format(DateTime.fromMillisecondsSinceEpoch(e.startMs))}'
                      : e.allDay
                      ? 'All day'
                      : '${_fmtTime.format(DateTime.fromMillisecondsSinceEpoch(e.startMs))}'
                            '${e.endMs == null ? '' : '–${_fmtTime.format(DateTime.fromMillisecondsSinceEpoch(e.endMs!))}'}',
                ),
                onTap: () => _openEntry(context, e),
                onLongPress: e.isTask
                    ? null
                    : () {
                        // Event management lives in the Calendar tab.
                      },
              ),
          SectionLabel('Recent notes'),
          if (recentTiles.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('No notes yet.'),
            )
          else
            for (final tile in recentTiles)
              ListTile(
                leading: const Icon(Icons.sticky_note_2_outlined),
                title: Text(
                  tile.note.title.isEmpty ? '(untitled)' : tile.note.title,
                ),
                subtitle: Text(
                  '${timeAgo(DateTime.fromMillisecondsSinceEpoch(tile.note.updatedAt))} · '
                  '${tile.note.body.replaceAll('\n', ' ').trim()}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => NoteViewScreen(noteId: tile.note.id),
                  ),
                ),
              ),
          if (nothingAtAll) ...[
            const SizedBox(height: 24),
            EmptyState(
              icon: Icons.auto_awesome_outlined,
              title: 'A quiet day',
              hint: 'Capture a task or jot a note with the button below.',
            ),
          ],
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _quickCapture(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Capture'),
      ),
    );
  }

  String _greeting(DateTime now) {
    if (now.hour < 5) return 'Good night';
    if (now.hour < 12) return 'Good morning';
    if (now.hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  void _openEntry(BuildContext context, AgendaEntry e) {
    final noteId = e.taskNoteId;
    if (noteId != null) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => NoteViewScreen(noteId: noteId)),
      );
    }
  }

  void _quickCapture(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                leading: const Icon(Icons.note_add_outlined),
                title: const Text('New note'),
                subtitle: const Text('Open the markdown editor'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    ctx,
                    MaterialPageRoute(builder: (_) => const NoteEditScreen()),
                  );
                },
              ),
              const Divider(height: 1),
              _QuickTaskForm(onDone: () => Navigator.pop(ctx)),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayProgressCard extends StatelessWidget {
  const _DayProgressCard({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final progress = total == 0 ? 0.0 : done / total;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '$done of $total done',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                Icon(
                  done == total
                      ? Icons.celebration_outlined
                      : Icons.flag_outlined,
                  size: 20,
                  color: scheme.primary,
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge(this.count);

  final int count;

  @override
  Widget build(BuildContext context) {
    return Badge(label: Text('$count'));
  }
}

class _QuickTaskForm extends ConsumerStatefulWidget {
  const _QuickTaskForm({required this.onDone});

  final VoidCallback onDone;

  @override
  ConsumerState<_QuickTaskForm> createState() => _QuickTaskFormState();
}

class _QuickTaskFormState extends ConsumerState<_QuickTaskForm> {
  late final TextEditingController _ctrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _ctrl.text.trim();
    if (title.isEmpty || _saving) return;
    setState(() => _saving = true);
    final db = ref.read(dbProvider);
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    // "Due today" default: end of day so it lands in Today until midnight.
    final dueEnd = startOfDay(DateTime.now())
        .add(const Duration(days: 1))
        .subtract(const Duration(minutes: 1))
        .millisecondsSinceEpoch;
    await db
        .into(db.tasks)
        .insert(
          TasksCompanion.insert(
            title: title,
            createdAt: nowMs,
            updatedAt: nowMs,
            dueAt: Value(dueEnd),
          ),
        );
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _ctrl,
              autofocus: true,
              onSubmitted: (_) => _save(),
              decoration: const InputDecoration(hintText: 'Task for today…'),
            ),
          ),
          IconButton(
            tooltip: 'Add task',
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.check_circle),
          ),
        ],
      ),
    );
  }
}

class _DashboardTaskTile extends ConsumerWidget {
  const _DashboardTaskTile({required this.task, this.tinted = false});

  final Task task;
  final bool tinted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: tinted ? scheme.errorContainer.withValues(alpha: 0.35) : null,
        borderRadius: BorderRadius.circular(14),
      ),
      child: CheckboxListTile(
        controlAffinity: ListTileControlAffinity.leading,
        value: false,
        onChanged: (_) async => await setTaskCompleted(ref, task, done: true),
        title: Text(task.title),
        subtitle: task.dueAt == null
            ? null
            : Text(
                'Was due ${_fmtTime.format(DateTime.fromMillisecondsSinceEpoch(task.dueAt!))}',
                style: TextStyle(color: scheme.onErrorContainer),
              ),
        secondary: task.noteId == null
            ? null
            : IconButton(
                icon: const Icon(Icons.link),
                tooltip: 'Open linked note',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => NoteViewScreen(noteId: task.noteId!),
                  ),
                ),
              ),
      ),
    );
  }
}
