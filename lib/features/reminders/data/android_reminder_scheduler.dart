import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Result of a native schedule attempt.
class ScheduleResult {
  const ScheduleResult({
    required this.ok,
    required this.exact,
    this.eventId,
    this.triggerAtMillis,
    this.error,
  });

  final bool ok;
  final bool exact;
  final String? eventId;
  final int? triggerAtMillis;
  final String? error;

  factory ScheduleResult.fromMap(Map<dynamic, dynamic> map) {
    return ScheduleResult(
      ok: map['ok'] == true,
      exact: map['exact'] == true,
      eventId: map['eventId'] as String?,
      triggerAtMillis: (map['triggerAtMillis'] as num?)?.toInt(),
      error: map['error'] as String?,
    );
  }
}

/// Flutter ↔ Android MethodChannel for AlarmManager reminder scheduling.
///
/// Native side stores a schedule snapshot for reboot recovery and tags each
/// firing with an event id for Milestone 12 idempotent RemoteInput saves.
class AndroidReminderScheduler {
  AndroidReminderScheduler({
    MethodChannel? channel,
    @visibleForTesting this.forceSupported = false,
  }) : _channel =
           channel ?? const MethodChannel('com.dulmina.moneymanager/reminders');

  final MethodChannel _channel;
  final bool forceSupported;

  bool get isSupported =>
      forceSupported ||
      (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  Future<ScheduleResult> schedule({
    required int reminderId,
    required int categoryId,
    required String title,
    required String message,
    required DateTime triggerAt,
    required int hour,
    required int minute,
    required String recurrenceType,
    required String recurrenceJson,
    DateTime? oneTimeAt,
  }) async {
    if (!isSupported) {
      return const ScheduleResult(
        ok: false,
        exact: false,
        error: 'unsupported',
      );
    }
    final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>('schedule', {
      'reminderId': reminderId,
      'categoryId': categoryId,
      'title': title,
      'message': message,
      'triggerAtMillis': triggerAt.millisecondsSinceEpoch,
      'hour': hour,
      'minute': minute,
      'recurrenceType': recurrenceType,
      'recurrenceJson': recurrenceJson,
      'oneTimeAtMillis': oneTimeAt?.millisecondsSinceEpoch,
    });
    if (raw == null) {
      return const ScheduleResult(
        ok: false,
        exact: false,
        error: 'null_result',
      );
    }
    return ScheduleResult.fromMap(raw);
  }

  Future<void> cancel(int reminderId) async {
    if (!isSupported) return;
    await _channel.invokeMethod<void>('cancel', {'reminderId': reminderId});
  }

  Future<void> cancelAll() async {
    if (!isSupported) return;
    await _channel.invokeMethod<void>('cancelAll');
  }

  Future<int> rescheduleAll(List<Map<String, Object?>> schedules) async {
    if (!isSupported) return 0;
    final count = await _channel.invokeMethod<int>('rescheduleAll', {
      'schedules': schedules,
    });
    return count ?? 0;
  }

  Future<bool> canScheduleExactAlarms() async {
    if (!isSupported) return false;
    final value = await _channel.invokeMethod<bool>('canScheduleExactAlarms');
    return value ?? false;
  }

  Future<void> openExactAlarmSettings() async {
    if (!isSupported) return;
    await _channel.invokeMethod<void>('openExactAlarmSettings');
  }

  Future<void> openNotificationSettings() async {
    if (!isSupported) return;
    await _channel.invokeMethod<void>('openNotificationSettings');
  }

  Future<bool> areNotificationsEnabled() async {
    if (!isSupported) return false;
    final value = await _channel.invokeMethod<bool>('areNotificationsEnabled');
    return value ?? false;
  }

  Future<bool> requestNotificationPermission() async {
    if (!isSupported) return false;
    final value = await _channel.invokeMethod<bool>(
      'requestNotificationPermission',
    );
    return value ?? false;
  }
}
