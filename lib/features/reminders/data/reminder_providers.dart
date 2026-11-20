import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../domain/recurrence.dart';
import 'android_reminder_scheduler.dart';
import 'reminder_alarm_sync.dart';
import 'reminder_permission_service.dart';
import 'reminder_repository.dart';

final reminderRepositoryProvider = Provider<ReminderRepository>((ref) {
  return ReminderRepository(ref.watch(appDatabaseProvider));
});

final androidReminderSchedulerProvider = Provider<AndroidReminderScheduler>((
  ref,
) {
  return AndroidReminderScheduler();
});

final reminderPermissionServiceProvider = Provider<ReminderPermissionService>((
  ref,
) {
  return ReminderPermissionService(
    scheduler: ref.watch(androidReminderSchedulerProvider),
  );
});

final reminderAlarmSyncProvider = Provider<ReminderAlarmSync>((ref) {
  return ReminderAlarmSync(
    repository: ref.watch(reminderRepositoryProvider),
    scheduler: ref.watch(androidReminderSchedulerProvider),
  );
});

final remindersProvider = StreamProvider<List<Reminder>>((ref) {
  return ref.watch(reminderRepositoryProvider).watchAll();
});

/// High-level reminder mutations that keep Android alarms in sync.
final reminderActionsProvider = Provider<ReminderActions>((ref) {
  return ReminderActions(
    repository: ref.watch(reminderRepositoryProvider),
    alarmSync: ref.watch(reminderAlarmSyncProvider),
  );
});

class ReminderActions {
  ReminderActions({required this.repository, required this.alarmSync});

  final ReminderRepository repository;
  final ReminderAlarmSync alarmSync;

  Future<int> create({
    required String title,
    required String message,
    required int categoryId,
    required int hour,
    required int minute,
    required ReminderRecurrence recurrence,
    DateTime? oneTimeAt,
    bool isEnabled = true,
    int? snoozeMinutes,
  }) async {
    final id = await repository.create(
      title: title,
      message: message,
      categoryId: categoryId,
      hour: hour,
      minute: minute,
      recurrence: recurrence,
      oneTimeAt: oneTimeAt,
      isEnabled: isEnabled,
      snoozeMinutes: snoozeMinutes,
    );
    final reminder = await repository.getById(id);
    if (reminder != null) {
      await alarmSync.syncReminder(reminder);
    }
    return id;
  }

  Future<void> update({
    required int id,
    required String title,
    required String message,
    required int categoryId,
    required int hour,
    required int minute,
    required ReminderRecurrence recurrence,
    DateTime? oneTimeAt,
    required bool isEnabled,
    int? snoozeMinutes,
  }) async {
    await repository.update(
      id: id,
      title: title,
      message: message,
      categoryId: categoryId,
      hour: hour,
      minute: minute,
      recurrence: recurrence,
      oneTimeAt: oneTimeAt,
      isEnabled: isEnabled,
      snoozeMinutes: snoozeMinutes,
    );
    final reminder = await repository.getById(id);
    if (reminder != null) {
      await alarmSync.syncReminder(reminder);
    } else {
      await alarmSync.cancelReminder(id);
    }
  }

  Future<void> setEnabled(int id, bool enabled) async {
    await repository.setEnabled(id, enabled);
    final reminder = await repository.getById(id);
    if (reminder != null) {
      await alarmSync.syncReminder(reminder);
    }
  }

  Future<void> delete(int id) async {
    await repository.delete(id);
    await alarmSync.cancelReminder(id);
  }

  Future<int> resyncAll() => alarmSync.syncAll();
}
