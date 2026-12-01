import '../../../core/database/app_database.dart';
import '../domain/recurrence.dart';
import 'android_reminder_scheduler.dart';
import 'reminder_repository.dart';

/// Keeps Android AlarmManager in sync with Drift reminder rows.
class ReminderAlarmSync {
  ReminderAlarmSync({
    required this.repository,
    AndroidReminderScheduler? scheduler,
  }) : _scheduler = scheduler ?? AndroidReminderScheduler();

  final ReminderRepository repository;
  final AndroidReminderScheduler _scheduler;
  final _recurrenceScheduler = const RecurrenceScheduler();

  Future<ScheduleResult?> syncReminder(Reminder reminder) async {
    if (!_scheduler.isSupported) return null;

    if (!reminder.isEnabled) {
      await _scheduler.cancel(reminder.id);
      return null;
    }

    final trigger = await _resolveTrigger(reminder);
    if (trigger == null) {
      await _scheduler.cancel(reminder.id);
      return null;
    }

    return _scheduler.schedule(
      reminderId: reminder.id,
      categoryId: reminder.categoryId,
      title: reminder.title,
      message: reminder.message,
      triggerAt: trigger,
      hour: reminder.hour,
      minute: reminder.minute,
      recurrenceType: reminder.recurrenceType,
      recurrenceJson: reminder.recurrenceJson,
      oneTimeAt: reminder.oneTimeAt?.toLocal(),
    );
  }

  Future<void> cancelReminder(int reminderId) async {
    await _scheduler.cancel(reminderId);
  }

  /// Full reconcile used on app start and after reboot-driven Flutter launch.
  Future<int> syncAll() async {
    if (!_scheduler.isSupported) return 0;
    final reminders = await repository.watchAll().first;
    final schedules = <Map<String, Object?>>[];

    for (final reminder in reminders) {
      if (!reminder.isEnabled) {
        await _scheduler.cancel(reminder.id);
        continue;
      }

      final trigger = await _resolveTrigger(reminder);
      if (trigger == null) {
        await _scheduler.cancel(reminder.id);
        continue;
      }

      schedules.add({
        'reminderId': reminder.id,
        'categoryId': reminder.categoryId,
        'title': reminder.title,
        'message': reminder.message,
        'triggerAtMillis': trigger.millisecondsSinceEpoch,
        'enabled': true,
        'hour': reminder.hour,
        'minute': reminder.minute,
        'recurrenceType': reminder.recurrenceType,
        'recurrenceJson': reminder.recurrenceJson,
        'oneTimeAtMillis': reminder.oneTimeAt?.millisecondsSinceEpoch,
      });
    }

    return _scheduler.rescheduleAll(schedules);
  }

  Future<DateTime?> _resolveTrigger(Reminder reminder) async {
    var trigger = reminder.nextScheduledAt?.toLocal();
    final now = DateTime.now();
    if (trigger != null && trigger.isAfter(now)) {
      return trigger;
    }

    ReminderRecurrence recurrence;
    try {
      recurrence = ReminderRecurrence.fromJson(reminder.recurrenceJson);
    } catch (_) {
      return null;
    }

    final next = _recurrenceScheduler.nextOccurrence(
      recurrence: recurrence,
      hour: reminder.hour,
      minute: reminder.minute,
      after: now,
      oneTimeAt: reminder.oneTimeAt,
    );
    if (next != null) {
      await repository.updateNextScheduledAt(reminder.id, next);
    } else if (reminder.nextScheduledAt != null) {
      await repository.updateNextScheduledAt(reminder.id, null);
    }
    return next;
  }
}
