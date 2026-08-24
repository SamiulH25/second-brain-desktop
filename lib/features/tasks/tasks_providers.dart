import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../core/db/db_provider.dart';
import '../../core/notifications/notification_service.dart';
import '../calendar/agenda.dart';
import 'scheduling.dart';

/// Live feed of every task, newest activity first; the screen groups them.
final tasksListProvider = StreamProvider<List<Task>>((ref) {
  final db = ref.watch(dbProvider);
  return (db.select(
    db.tasks,
  )..orderBy([(t) => OrderingTerm.desc(t.dueAt)])).watch();
});

/// Toggles a task's completion state and keeps its pending reminder
/// consistent: completing cancels the alarm; un-completing re-arms it when
/// [nextReminderDate] matches. Returns nothing; writes go through dbProvider.
Future<void> setTaskCompleted(
  WidgetRef ref,
  Task task, {
  required bool done,
}) async {
  final db = ref.read(dbProvider);
  final nowMs = DateTime.now().millisecondsSinceEpoch;

  var notificationId = task.notificationId;
  if (notificationId != null) {
    await notificationService.cancelTaskReminder(notificationId);
    notificationId = null;
  }

  if (!done) {
    final next = nextReminderDate(dueAt: task.dueAt, completedAt: null);
    if (next != null) {
      notificationId = await notificationService.scheduleTaskReminder(
        title: task.title,
        taskIdHint: task.id,
        dueAtMs: task.dueAt!,
      );
    }
  }

  await (db.update(db.tasks)..where((t) => t.id.equals(task.id))).write(
    TasksCompanion(
      completedAt: Value(done ? nowMs : null),
      notificationId: Value(notificationId),
      updatedAt: Value(nowMs),
    ),
  );
}

/// Top 20 notes whose title or body contains [query], most recently
/// updated first — used by the task editor's linked-note picker.
final noteSuggestionsProvider = FutureProvider.family<List<Note>, String>((
  ref,
  query,
) async {
  final db = ref.watch(dbProvider);
  final q = query.trim();
  if (q.isEmpty) {
    return (db.select(db.notes)
          ..orderBy([(n) => OrderingTerm.desc(n.updatedAt)])
          ..limit(20))
        .get();
  }
  final pattern = '%$q%';
  return (db.select(db.notes)
        ..where((n) => n.title.like(pattern) | n.body.like(pattern))
        ..orderBy([(n) => OrderingTerm.desc(n.updatedAt)])
        ..limit(20))
      .get();
});

/// Completes the task behind an [AgendaEntry] row shown in the Calendar or
/// Today tabs. No-op for event entries or missing rows.
Future<void> completeAgendaTask(WidgetRef ref, AgendaEntry entry) async {
  final id = entry.taskId;
  if (!entry.isTask || id == null) return;
  final db = ref.read(dbProvider);
  final task = await (db.select(
    db.tasks,
  )..where((t) => t.id.equals(id))).getSingleOrNull();
  if (task == null) return;
  await setTaskCompleted(ref, task, done: true);
}
