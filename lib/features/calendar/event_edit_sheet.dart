import 'package:device_calendar_plus/device_calendar_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/db/database.dart';
import 'calendar_repository.dart';

final _fmtDay = DateFormat('EEE, MMM d');
final _fmtTime = DateFormat('HH:mm');

/// Create/edit sheet for device-calendar events. [existing] non-null edits
/// that cached event; otherwise a new event is created on [initialDay].
class EventEditSheet extends ConsumerStatefulWidget {
  const EventEditSheet({
    super.key,
    this.existing,
    required this.initialDay,
    required this.calendars,
  });

  final CachedEvent? existing;
  final DateTime initialDay;
  final List<Calendar> calendars;

  static Future<void> show(
    BuildContext context, {
    CachedEvent? existing,
    DateTime? initialDay,
    List<Calendar> calendars = const [],
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => EventEditSheet(
        existing: existing,
        initialDay: initialDay ?? DateTime.now(),
        calendars: calendars,
      ),
    );
  }

  @override
  ConsumerState<EventEditSheet> createState() => _EventEditSheetState();
}

class _EventEditSheetState extends ConsumerState<EventEditSheet> {
  late final TextEditingController _titleCtrl;
  late bool _allDay;
  late DateTime _start;
  late DateTime _end;
  Calendar? _calendar;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _titleCtrl = TextEditingController(text: existing.title);
      _allDay = existing.allDay;
      _start = DateTime.fromMillisecondsSinceEpoch(existing.startMs);
      _end = DateTime.fromMillisecondsSinceEpoch(existing.endMs);
    } else {
      _titleCtrl = TextEditingController();
      _allDay = false;
      final base = DateTime(
        widget.initialDay.year,
        widget.initialDay.month,
        widget.initialDay.day,
        10,
      );
      _start = base;
      _end = base.add(const Duration(hours: 1));
    }
    _pickDefaultCalendar();
  }

  void _pickDefaultCalendar() {
    // Default to the first writable calendar; keep the source calendar of an
    // existing event even if it is read-only.
    final writable = widget.calendars
        .where((c) => !c.readOnly)
        .toList(growable: false);
    final id = widget.existing?.calendarId;
    _calendar = writable.isEmpty
        ? null
        : writable.firstWhere((c) => c.id == id, orElse: () => writable.first);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickStart() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime(_start.year - 2),
      lastDate: DateTime(_start.year + 2),
    );
    if (d == null || !mounted) return;
    var newStart = DateTime(d.year, d.month, d.day, _start.hour, _start.minute);
    if (!_allDay) {
      final t = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(newStart),
      );
      if (t != null) {
        newStart = DateTime(d.year, d.month, d.day, t.hour, t.minute);
      }
    }
    if (!mounted) return;
    setState(() {
      _start = newStart;
      if (_end.isBefore(_start)) _end = _start.add(const Duration(hours: 1));
    });
  }

  Future<void> _pickEnd() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _end,
      firstDate: DateTime(_end.year - 2),
      lastDate: DateTime(_end.year + 2),
    );
    if (d == null || !mounted) return;
    var newEnd = DateTime(d.year, d.month, d.day, _end.hour, _end.minute);
    if (!_allDay) {
      final t = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(newEnd),
      );
      if (t != null) {
        newEnd = DateTime(d.year, d.month, d.day, t.hour, t.minute);
      }
    }
    if (!mounted) return;
    setState(() => _end = newEnd);
  }

  Future<void> _save() async {
    if (_titleCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Title is required')));
      return;
    }
    if (!_end.isAfter(_start)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('End must be after start')));
      return;
    }
    final repo = ref.read(calendarRepositoryProvider);
    final title = _titleCtrl.text.trim();
    try {
      final existing = widget.existing;
      if (existing == null) {
        await repo.createEvent(
          title: title,
          calendarId: _calendar!.id,
          start: _start,
          end: _end,
          allDay: _allDay,
        );
      } else {
        await repo.updateEvent(
          eventId: existing.id,
          title: title,
          start: _start,
          end: _end,
          allDay: _allDay,
        );
      }
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not save event: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.existing == null ? 'New event' : 'Edit event',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _titleCtrl,
                autofocus: widget.existing == null,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  border: OutlineInputBorder(),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('All day'),
                value: _allDay,
                onChanged: (v) => setState(() {
                  _allDay = v;
                  if (v) {
                    _start = DateTime(_start.year, _start.month, _start.day);
                    _end = DateTime(_end.year, _end.month, _end.day + 1);
                  }
                }),
              ),
              Row(
                children: [
                  Expanded(
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Start'),
                      subtitle: Text(_label(_start)),
                      onTap: _pickStart,
                    ),
                  ),
                  Expanded(
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('End'),
                      subtitle: Text(_label(_end)),
                      onTap: _pickEnd,
                    ),
                  ),
                ],
              ),
              DropdownButtonFormField<Calendar>(
                initialValue: _calendar,
                decoration: const InputDecoration(labelText: 'Calendar'),
                items: [
                  for (final c in widget.calendars)
                    DropdownMenuItem(
                      value: c,
                      enabled:
                          !c.readOnly || c.id == widget.existing?.calendarId,
                      child: Text(c.name),
                    ),
                ],
                onChanged: (c) => setState(() => _calendar = c),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.check),
                label: const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _label(DateTime d) => _allDay
      ? _fmtDay.format(d)
      : '${_fmtDay.format(d)} · ${_fmtTime.format(d)}';
}
