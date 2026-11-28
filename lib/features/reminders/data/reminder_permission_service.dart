import 'dart:io';

import 'package:flutter/foundation.dart';

import 'android_reminder_scheduler.dart';

class ReminderPermissionStatus {
  const ReminderPermissionStatus({
    required this.notificationsGranted,
    required this.exactAlarmsAllowed,
  });

  final bool notificationsGranted;
  final bool exactAlarmsAllowed;

  /// Core reminder UX can continue with inexact alarms when exact is denied.
  bool get canShowReminders => notificationsGranted;
}

class ReminderPermissionService {
  ReminderPermissionService({AndroidReminderScheduler? scheduler})
    : _scheduler = scheduler ?? AndroidReminderScheduler();

  final AndroidReminderScheduler _scheduler;

  Future<ReminderPermissionStatus> currentStatus() async {
    if (kIsWeb || !Platform.isAndroid) {
      return const ReminderPermissionStatus(
        notificationsGranted: true,
        exactAlarmsAllowed: true,
      );
    }

    final notifications = await _scheduler.areNotificationsEnabled();
    final exact = await _scheduler.canScheduleExactAlarms();
    return ReminderPermissionStatus(
      notificationsGranted: notifications,
      exactAlarmsAllowed: exact,
    );
  }

  /// Requests notification permission. Exact alarms may require a settings jump.
  Future<ReminderPermissionStatus> requestNotificationPermission() async {
    if (kIsWeb || !Platform.isAndroid) {
      return currentStatus();
    }
    await _scheduler.requestNotificationPermission();
    return currentStatus();
  }

  Future<void> openExactAlarmSettings() => _scheduler.openExactAlarmSettings();

  Future<void> openNotificationSettings() =>
      _scheduler.openNotificationSettings();
}
