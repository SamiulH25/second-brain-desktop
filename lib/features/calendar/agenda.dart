import 'package:drift/drift.dart' show Variable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/db_provider.dart';

/// One row of a merged day agenda: either a device-calendar event (from the
/// EventCache) or a local task with a due time.
class AgendaEntry {
  const AgendaEntry({
    required this.key,
    required this.title,
    required this.allDay,
    required this.isTask,
    required this.startMs,
    this.endMs,
    this.eventId,
    this.taskId,
    this.taskNoteId,
  });

  final String key;
  final String title;
  final bool allDay;

  /// True when the entry comes from the Tasks table.
  final bool isTask;

  /// Sort key: event start / task due time, epoch millis.
  final int startMs;
  final int? endMs;

  /// EventCache id for events (device instance id).
  final String? eventId;

  /// Tasks table id for tasks.
  final int? taskId;

  /// Linked note id for tasks, used for navigation.
  final int? taskNoteId;
}

/// Device calendars whose events are shown. null means "all calendars"
/// (in-memory only, per v1 scope; resets on app restart).
final selectedCalendarIdsProvider = StateProvider<Set<String>?>((ref) => null);

/// Local-midnight helper shared by screens that bucket things into days.
DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);

/// Merged, sorted agenda for a local calendar [day]: events intersecting the
/// day plus open tasks due that day. All-day entries sort first, then by
/// start/due time, then title.
final agendaProvider = StreamProvider.family<List<AgendaEntry>, DateTime>((
  ref,
  day,
) {
  final db = ref.watch(dbProvider);
  final selected = ref.watch(selectedCalendarIdsProvider);

  final dayStart = startOfDay(day).millisecondsSinceEpoch;
  final dayEnd = startOfDay(day)
      .add(const Duration(days: 1))
      .millisecondsSinceEpoch;

  // Calendar filter: null/empty set = everything.
  final calVars = <Variable>[];
  var calFilter = '';
  if (selected != null && selected.isNotEmpty) {
    final placeholders = List.filled(selected.length, '?').join(', ');
    calFilter = 'AND calendar_id IN ($placeholders)';
    calVars.addAll(selected.map(Variable.withString));
  }
  // Binding order matches the SQL: the event branch tests
  // start_ms < dayEnd AND end_ms > dayStart; the task branch tests
  // due_at >= dayStart AND due_at < dayEnd.
  final variables = <Variable>[
    Variable.withInt(dayEnd),
    Variable.withInt(dayStart),
    ...calVars,
    Variable.withInt(dayStart),
    Variable.withInt(dayEnd),
  ];

  return db
      .customSelect(
        '''
    SELECT * FROM (
      SELECT id AS key, title, all_day AS all_day, 0 AS is_task,
             start_ms, end_ms, id AS event_id, NULL AS task_id,
             NULL AS task_note_id
      FROM event_cache
      WHERE start_ms < ? AND end_ms > ? $calFilter
      UNION ALL
      SELECT 'task-' || id AS key, title, 0 AS all_day, 1 AS is_task,
             due_at AS start_ms, due_at AS end_ms, NULL AS event_id,
             id AS task_id, note_id AS task_note_id
      FROM tasks
      WHERE completed_at IS NULL AND due_at >= ? AND due_at < ?
    )
    ORDER BY all_day DESC, start_ms ASC, title COLLATE NOCASE ASC
    ''',
        variables: variables,
        readsFrom: {db.eventCache, db.tasks},
      )
      .watch()
      .map(
        (rows) => rows
            .map(
              (r) => AgendaEntry(
                key: r.read<String>('key'),
                title: r.read<String>('title'),
                allDay: r.read<int>('all_day') == 1,
                isTask: r.read<int>('is_task') == 1,
                startMs: r.read<int>('start_ms'),
                endMs: r.readNullable<int>('end_ms'),
                eventId: r.readNullable<String>('event_id'),
                taskId: r.readNullable<int>('task_id'),
                taskNoteId: r.readNullable<int>('task_note_id'),
              ),
            )
            .toList(),
      );
});

/// Days with at least one agenda item inside the visible month (+/- one
/// month of padding), mapped from local midnight to open-item count.
/// Feeds TableCalendar's day markers.
final agendaCountProvider = StreamProvider.family<Map<DateTime, int>, DateTime>(
  (ref, monthFocus) {
    final db = ref.watch(dbProvider);
    final selected = ref.watch(selectedCalendarIdsProvider);

    final startMs = DateTime(
      monthFocus.year,
      monthFocus.month - 1,
      1,
    ).millisecondsSinceEpoch;
    final endMs = DateTime(
      monthFocus.year,
      monthFocus.month + 2,
      1,
    ).millisecondsSinceEpoch;

    final calVars = <Variable>[];
    var calFilter = '';
    if (selected != null && selected.isNotEmpty) {
      final placeholders = List.filled(selected.length, '?').join(', ');
      calFilter = 'AND calendar_id IN ($placeholders)';
      calVars.addAll(selected.map(Variable.withString));
    }

    return db
        .customSelect(
          '''
    SELECT d, SUM(c) AS total FROM (
      SELECT date(start_ms / 1000, 'unixepoch', 'localtime') AS d,
             COUNT(*) AS c
      FROM event_cache
      WHERE start_ms >= ? AND start_ms < ? $calFilter
      GROUP BY d
      UNION ALL
      SELECT date(due_at / 1000, 'unixepoch', 'localtime') AS d,
             COUNT(*) AS c
      FROM tasks
      WHERE completed_at IS NULL AND due_at IS NOT NULL
        AND due_at >= ? AND due_at < ?
      GROUP BY d
    ) GROUP BY d
    ''',
          variables: [
            Variable.withInt(startMs),
            Variable.withInt(endMs),
            ...calVars,
            Variable.withInt(startMs),
            Variable.withInt(endMs),
          ],
          readsFrom: {db.eventCache, db.tasks},
        )
        .watch()
        .map((rows) {
          final map = <DateTime, int>{};
          for (final r in rows) {
            final parts = r
                .read<String>('d')
                .split('-')
                .map((s) => int.parse(s))
                .toList();
            map[DateTime(parts[0], parts[1], parts[2])] = r.read<int>('total');
          }
          return map;
        });
  },
);
