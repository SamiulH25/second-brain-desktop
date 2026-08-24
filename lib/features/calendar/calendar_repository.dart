import 'package:device_calendar_plus/device_calendar_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../core/db/db_provider.dart';

/// Single seam between the app and the device system calendar provider.
/// UI code never calls device_calendar_plus directly; everything goes through
/// this repository, which keeps the EventCache table converged after every
/// operation.
class CalendarRepository {
  CalendarRepository(this._db);

  final AppDatabase _db;
  DeviceCalendar get _plugin => DeviceCalendar.instance;

  static const _lookback = Duration(days: 90);
  static const _horizon = Duration(days: 365);
  static bool _appStartSyncDone = false;

  /// Requests calendar permission. Returns true only when full read/write
  /// access is granted (read access is required to sync).
  Future<bool> ensurePermissions() async {
    final status = await _plugin.requestPermissions();
    return status == CalendarPermissionStatus.granted;
  }

  /// Device calendars available on this phone (Google-account-backed system
  /// calendars among them). Requires permission.
  Future<List<Calendar>> calendars() => _plugin.listCalendars();

  /// Full-window two-way sync: pulls events from every writable calendar into
  /// EventCache and drops stale rows by rebuilding the table inside one
  /// transaction. The OS-level Google account performs actual Google Calendar
  /// synchronization; this method only refreshes our local mirror of it.
  ///
  /// Returns false when calendar permission is missing (caller decides what
  /// to show).
  Future<bool> sync() async {
    if (!await ensurePermissions()) return false;
    final now = DateTime.now();
    final nowMs = now.millisecondsSinceEpoch;
    final events = await _plugin.listEvents(
      now.subtract(_lookback),
      now.add(_horizon),
    );
    await _db.transaction(() async {
      await _db.delete(_db.eventCache).go();
      if (events.isEmpty) return;
      await _db.batch((b) {
        b.insertAll(_db.eventCache, [
          for (final e in events)
            EventCacheCompanion.insert(
              // Recurring occurrences share eventId but have distinct
              // instanceIds — instanceId is the unique cache key.
              id: e.instanceId,
              calendarId: e.calendarId,
              title: e.title,
              startMs: e.startDate.millisecondsSinceEpoch,
              endMs: e.endDate.millisecondsSinceEpoch,
              allDay: e.isAllDay,
              lastSynced: nowMs,
            ),
        ]);
      });
    });
    return true;
  }

  /// One-shot sync guard so app start triggers exactly one pull per launch;
  /// later refreshes are manual or pull-to-refresh.
  Future<void> syncOncePerLaunch() async {
    if (_appStartSyncDone) return;
    _appStartSyncDone = true;
    await sync();
  }

  /// Creates a device event and converges the cache afterwards.
  Future<String> createEvent({
    required String title,
    required String calendarId,
    required DateTime start,
    required DateTime end,
    bool allDay = false,
  }) async {
    final eventId = await _plugin.createEvent(
      calendarId: calendarId,
      title: title,
      startDate: start,
      endDate: end,
      isAllDay: allDay,
    );
    await sync();
    return eventId;
  }

  /// Updates a device event's core fields and converges the cache.
  Future<void> updateEvent({
    required String eventId,
    required String title,
    required DateTime start,
    required DateTime end,
    bool allDay = false,
  }) async {
    await _plugin.updateEvent(
      eventId: eventId,
      title: title,
      startDate: start,
      endDate: end,
      isAllDay: allDay,
    );
    await sync();
  }

  /// Deletes a device event (whole series for recurring instances) and
  /// converges the cache.
  Future<void> deleteEvent(String eventId) async {
    await _plugin.deleteEvent(eventId: eventId);
    await sync();
  }
}

final calendarRepositoryProvider = Provider<CalendarRepository>(
  (ref) => CalendarRepository(ref.watch(dbProvider)),
);
