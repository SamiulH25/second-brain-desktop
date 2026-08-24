/// When a reminder for a task should fire, or null for "no reminder".
///
/// Pure rule: the task must have a [dueAt] strictly in the future and must
/// not be completed ([completedAt] set). Everything else yields null.
DateTime? nextReminderDate({required int? dueAt, required int? completedAt}) {
  if (dueAt == null || completedAt != null) return null;
  final due = DateTime.fromMillisecondsSinceEpoch(dueAt);
  if (!due.isAfter(DateTime.now())) return null;
  return due;
}
