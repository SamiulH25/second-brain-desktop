import 'dart:async';

import 'package:table_calendar/table_calendar.dart';

import 'package:device_calendar_plus/device_calendar_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/db/database.dart';
import '../../core/db/db_provider.dart';

import '../notes/note_view_screen.dart';
import 'agenda.dart';
import '../../core/ui/kit.dart';

import '../tasks/tasks_providers.dart' show completeAgendaTask;
import 'event_edit_sheet.dart';
import 'calendar_repository.dart';

final _fmtTime = DateFormat('HH:mm');
final _fmtDateTime = DateFormat('EEE, MMM d · HH:mm');

/// Month view of device-calendar events merged with local tasks due that day,
/// backed by the EventCache mirror of the system calendar provider.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late final CalendarRepository _repo;
  DateTime _focused = DateTime.now();
  DateTime _selected = DateTime.now();
  List<Calendar> _calendars = const [];
  bool _permGranted = false;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _repo = ref.read(calendarRepositoryProvider);
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    // First Calendar tab entry requests runtime permissions (plan Phase 4.1);
    // this also fires the once-per-launch background pull.
    final granted = await _repo.ensurePermissions();
    if (!mounted) return;
    setState(() => _permGranted = granted);
    await _loadCalendars();
    unawaited(_repo.syncOncePerLaunch());
  }

  Future<void> _loadCalendars() async {
    if (!_permGranted) return;
    try {
      final cals = await _repo.calendars();
      if (!mounted) return;
      setState(() => _calendars = cals);
    } catch (_) {
      // Listing can fail transiently while the provider initializes; the
      // manual resync path retries.
    }
  }

  Future<void> _manualSync() async {
    setState(() => _syncing = true);
    try {
      final ok = await _repo.sync();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ok ? 'Calendar synced' : 'Calendar permission missing'),
        ),
      );
      await _loadCalendars();
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  void _showFilterSheet() {
    final selected =
        ref.read(selectedCalendarIdsProvider)?.toSet() ??
        _calendars.map((c) => c.id).toSet();
    var working = selected;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text('Shown calendars'),
                trailing: TextButton(
                  onPressed: () {
                    ref.read(selectedCalendarIdsProvider.notifier).state = null;
                    Navigator.pop(ctx);
                  },
                  child: const Text('All'),
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final cal in _calendars)
                      CheckboxListTile(
                        value: working.contains(cal.id),
                        title: Text(cal.name),
                        subtitle: cal.accountName == null
                            ? null
                            : Text(cal.accountName!),
                        onChanged: (on) => setSheet(
                          () => on!
                              ? working.add(cal.id)
                              : working.remove(cal.id),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton(
                  onPressed: () {
                    ref.read(selectedCalendarIdsProvider.notifier).state =
                        working;
                    Navigator.pop(ctx);
                  },
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openEditor({CachedEvent? existing}) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => EventEditSheet(
        existing: existing,
        initialDay: _selected,
        calendars: _calendars,
      ),
    );
  }

  Future<void> _entryActions(AgendaEntry e) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit'),
              onTap: () => Navigator.pop(ctx, 'edit'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Delete'),
              onTap: () => Navigator.pop(ctx, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null || e.eventId == null) return;
    if (action == 'edit') {
      final db = ref.read(dbProvider);
      final cached = await (db.select(
        db.eventCache,
      )..where((ev) => ev.id.equals(e.eventId!))).getSingleOrNull();
      if (cached != null && mounted) await _openEditor(existing: cached);
    } else if (action == 'delete') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Delete event?'),
          content: Text('“${e.title}” will be removed from your calendar.'),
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
      if (ok == true) await _repo.deleteEvent(e.eventId!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final agendaAsync = ref.watch(agendaProvider(startOfDay(_selected)));
    final dayCounts =
        ref.watch(agendaCountProvider(startOfDay(_focused))).valueOrNull ??
        const <DateTime, int>{};
    final now = DateTime.now();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendar'),
        actions: [
          IconButton(
            tooltip: 'Re-sync',
            onPressed: _syncing ? null : _manualSync,
            icon: _syncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync),
          ),
          IconButton(
            tooltip: 'Choose calendars',
            onPressed: _calendars.isEmpty ? null : _showFilterSheet,
            icon: const Icon(Icons.filter_alt_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          if (!_permGranted)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Card(
                child: ListTile(
                  leading: const Icon(Icons.lock_outline),
                  title: const Text('Calendar access needed'),
                  subtitle: const Text(
                    'Grant calendar permission to sync with your Google account.',
                  ),
                  trailing: FilledButton(
                    onPressed: () async {
                      final ok = await _repo.ensurePermissions();
                      if (!mounted) return;
                      setState(() => _permGranted = ok);
                      await _loadCalendars();
                    },
                    child: const Text('Grant'),
                  ),
                ),
              ),
            ),
          TableCalendar(
            firstDay: DateTime(now.year - 2),
            lastDay: DateTime(now.year + 2),
            focusedDay: _focused,
            selectedDayPredicate: (d) => isSameDay(d, _selected),
            onDaySelected: (sel, foc) => setState(() {
              _selected = sel;
              _focused = foc;
            }),
            onPageChanged: (foc) => _focused = foc,
            calendarFormat: CalendarFormat.month,
            headerStyle: const HeaderStyle(formatButtonVisible: false),
            availableCalendarFormats: const {CalendarFormat.month: 'Month'},
            startingDayOfWeek: StartingDayOfWeek.monday,
            calendarBuilders: CalendarBuilders(
              markerBuilder: (context, day, events) {
                final count = dayCounts[startOfDay(day)] ?? 0;
                if (count == 0) return null;
                return Align(
                  alignment: Alignment.bottomCenter,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < 3 && i < count; i++)
                        Container(
                          width: 6,
                          height: 6,
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Theme.of(context).colorScheme.primary
                                .withValues(
                                  alpha: count > 3 && i == 2 ? 0.45 : 1,
                                ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                await _repo.sync();
                await _loadCalendars();
              },
              child: agendaAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) =>
                    const Center(child: Text('Could not load agenda.')),
                data: (entries) => entries.isEmpty
                    ? ListView(
                        children: const [
                          SizedBox(height: 48),
                          EmptyState(
                            icon: Icons.event_available_outlined,
                            title: 'Nothing scheduled',
                            hint: 'Pull to refresh, or tap Event to add one.',
                          ),
                          SizedBox(height: 240),
                        ],
                      )
                    : ListView.builder(
                        itemCount: entries.length,
                        itemBuilder: (context, i) {
                          final e = entries[i];
                          return ListTile(
                            leading: e.isTask
                                ? Checkbox(
                                    value: false,
                                    onChanged: (_) =>
                                        completeAgendaTask(ref, e),
                                  )
                                : Icon(e.allDay ? Icons.event : Icons.schedule),
                            title: Text(e.title),
                            trailing: TimePill(_subtitleFor(e)),
                            onTap: () async {
                              if (e.taskNoteId != null) {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        NoteViewScreen(noteId: e.taskNoteId!),
                                  ),
                                );
                              }
                            },
                            onLongPress: e.isTask
                                ? null
                                : () => _entryActions(e),
                          );
                        },
                      ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(),
        icon: const Icon(Icons.event_available),
        label: const Text('Event'),
      ),
    );
  }

  String _subtitleFor(AgendaEntry e) {
    if (e.isTask) {
      return 'Task due ${_fmtTime.format(DateTime.fromMillisecondsSinceEpoch(e.startMs))}';
    }
    if (e.allDay) return 'All day';
    final s = DateTime.fromMillisecondsSinceEpoch(e.startMs);
    final endMs = e.endMs;
    if (endMs == null) return _fmtTime.format(s);
    final en = DateTime.fromMillisecondsSinceEpoch(endMs);
    return '${_fmtTime.format(s)} – '
        '${isSameDay(s, en) ? _fmtTime.format(en) : _fmtDateTime.format(en)}';
  }
}
