import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_productivity_app/core/notifications/notification_service.dart';
import 'package:mobile_productivity_app/features/tasks/scheduling.dart';

void main() {
  group('nextReminderDate', () {
    test('returns the due date for a future, open task', () {
      final due = DateTime.now().add(const Duration(hours: 2));
      final next = nextReminderDate(
        dueAt: due.millisecondsSinceEpoch,
        completedAt: null,
      );
      expect(next, isNotNull);
      // Reminder fires at the stored millisecond precision.
      expect(next!.millisecondsSinceEpoch, due.millisecondsSinceEpoch);
    });

    test('returns null for an overdue task', () {
      final past = DateTime.now().subtract(const Duration(days: 1));
      expect(
        nextReminderDate(dueAt: past.millisecondsSinceEpoch, completedAt: null),
        isNull,
      );
    });

    test('returns null when dueAt is exactly now', () {
      final now = DateTime.now();
      expect(
        nextReminderDate(dueAt: now.millisecondsSinceEpoch, completedAt: null),
        isNull,
      );
    });

    test('returns null for a completed task even with a future due date', () {
      final due = DateTime.now().add(const Duration(days: 2));
      final done = DateTime.now().millisecondsSinceEpoch;
      expect(
        nextReminderDate(dueAt: due.millisecondsSinceEpoch, completedAt: done),
        isNull,
      );
    });

    test('returns null when there is no due date', () {
      expect(nextReminderDate(dueAt: null, completedAt: null), isNull);
    });
  });

  group('NotificationService.notificationIdForTask', () {
    test('is deterministic per task id', () {
      expect(
        NotificationService.notificationIdForTask(42),
        NotificationService.notificationIdForTask(42),
      );
    });

    test('differs across task ids and fits a positive int32', () {
      final ids = [
        for (var i = 1; i <= 100; i++)
          NotificationService.notificationIdForTask(i),
      ];
      expect(ids.toSet().length, 100);
      for (final id in ids) {
        expect(id, inInclusiveRange(0, 0x7fffffff));
      }
    });
  });
}
