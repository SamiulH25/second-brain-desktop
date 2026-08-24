import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_10y.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// App-wide wrapper around flutter_local_notifications.
///
/// Owns timezone setup, the `reminders` Android channel, permission
/// requests, and exact-alarm scheduling with an inexact fallback. Safe to
/// call [init] more than once; call it once at app startup before use.
class NotificationService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  static const String _channelId = 'reminders';
  static const String _channelName = 'Reminders';

  /// Deterministic notification id for a task id so re-scheduling replaces
  /// the previous alarm instead of piling up new ones.
  static int notificationIdForTask(int taskId) => taskId % 0x7fffffff;

  /// Initialize the timezone database and the notification plugin.
  /// Idempotent: later calls are no-ops.
  Future<void> init() async {
    if (_initialized) return;

    tzdata.initializeTimeZones();
    final local = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(local.identifier));

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(settings: settings);

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: 'Task due-date reminders',
        importance: Importance.high,
      ),
    );

    _initialized = true;
  }

  /// Schedule a reminder exactly at [dueAtMs] (epoch millis).
  ///
  /// Requests POST_NOTIFICATIONS on first use. Tries exact alarms first and
  /// falls back to inexact scheduling when the platform denies them.
  /// Returns the notification id to store on the task row, or null when
  /// nothing was scheduled (due date in the past).
  Future<int?> scheduleTaskReminder({
    required String title,
    required int taskIdHint,
    required int dueAtMs,
  }) async {
    if (dueAtMs <= DateTime.now().millisecondsSinceEpoch) return null;

    await init();
    await _requestPermissionIfNeeded();

    final id = notificationIdForTask(taskIdHint);
    final scheduled = tz.TZDateTime.from(
      DateTime.fromMillisecondsSinceEpoch(dueAtMs),
      tz.local,
    );
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: 'Task due-date reminders',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: 'Task is due now',
        scheduledDate: scheduled,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: 'task:$taskIdHint',
      );
    } on PlatformException {
      // Exact alarms denied (or unsupported): degrade to inexact rather
      // than losing the reminder entirely.
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: 'Task is due now',
        scheduledDate: scheduled,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexact,
        payload: 'task:$taskIdHint',
      );
    }
    return id;
  }

  /// Cancel a previously scheduled task reminder.
  Future<void> cancelTaskReminder(int notificationId) async {
    await init();
    await _plugin.cancel(id: notificationId);
  }

  Future<void> _requestPermissionIfNeeded() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.requestNotificationsPermission();
  }
}

final notificationService = NotificationService();
