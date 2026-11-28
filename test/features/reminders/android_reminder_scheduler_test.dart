import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/features/reminders/data/android_reminder_scheduler.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.dulmina.moneymanager/reminders');
  final log = <MethodCall>[];

  setUp(() {
    log.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          log.add(call);
          switch (call.method) {
            case 'schedule':
              return {
                'ok': true,
                'exact': false,
                'eventId': '1-100',
                'triggerAtMillis': 100,
              };
            case 'cancel':
            case 'cancelAll':
              return true;
            case 'rescheduleAll':
              return 2;
            case 'canScheduleExactAlarms':
              return false;
            case 'areNotificationsEnabled':
              return true;
            case 'requestNotificationPermission':
              return true;
            case 'openExactAlarmSettings':
            case 'openNotificationSettings':
              return null;
            default:
              return null;
          }
        });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('ScheduleResult.fromMap maps native fields', () {
    final result = ScheduleResult.fromMap({
      'ok': true,
      'exact': true,
      'eventId': '9-1',
      'triggerAtMillis': 42,
    });
    expect(result.ok, isTrue);
    expect(result.exact, isTrue);
    expect(result.eventId, '9-1');
    expect(result.triggerAtMillis, 42);
  });

  test('schedule sends recurrence metadata to native channel', () async {
    final scheduler = AndroidReminderScheduler(
      channel: channel,
      forceSupported: true,
    );
    final trigger = DateTime.utc(2030, 1, 15, 9, 30);
    final oneTime = DateTime.utc(2030, 2, 1, 8);

    final result = await scheduler.schedule(
      reminderId: 11,
      categoryId: 3,
      title: 'Breakfast',
      message: 'How much did you spend?',
      triggerAt: trigger,
      hour: 9,
      minute: 30,
      recurrenceType: 'weekly',
      recurrenceJson: '{"weekdays":[1,5]}',
      oneTimeAt: oneTime,
    );

    expect(result.ok, isTrue);
    expect(result.eventId, '1-100');
    expect(log, hasLength(1));
    expect(log.single.method, 'schedule');
    final args = log.single.arguments as Map;
    expect(args['reminderId'], 11);
    expect(args['categoryId'], 3);
    expect(args['title'], 'Breakfast');
    expect(args['hour'], 9);
    expect(args['minute'], 30);
    expect(args['recurrenceType'], 'weekly');
    expect(args['recurrenceJson'], '{"weekdays":[1,5]}');
    expect(args['triggerAtMillis'], trigger.millisecondsSinceEpoch);
    expect(args['oneTimeAtMillis'], oneTime.millisecondsSinceEpoch);
  });

  test('cancel and rescheduleAll invoke channel when forced', () async {
    final scheduler = AndroidReminderScheduler(
      channel: channel,
      forceSupported: true,
    );
    await scheduler.cancel(7);
    final count = await scheduler.rescheduleAll([
      {
        'reminderId': 1,
        'categoryId': 2,
        'title': 'Breakfast',
        'message': 'How much?',
        'triggerAtMillis': 123,
        'enabled': true,
        'hour': 9,
        'minute': 0,
        'recurrenceType': 'daily',
        'recurrenceJson': '{}',
      },
    ]);

    expect(log.map((c) => c.method), ['cancel', 'rescheduleAll']);
    expect(count, 2);
    expect(log.first.arguments, {'reminderId': 7});
  });

  test('notification permission methods invoke channel when forced', () async {
    final scheduler = AndroidReminderScheduler(
      channel: channel,
      forceSupported: true,
    );

    final enabled = await scheduler.areNotificationsEnabled();
    final requested = await scheduler.requestNotificationPermission();

    expect(enabled, isTrue);
    expect(requested, isTrue);
    expect(log.map((c) => c.method), [
      'areNotificationsEnabled',
      'requestNotificationPermission',
    ]);
  });

  test('unsupported platform returns early without channel call', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final scheduler = AndroidReminderScheduler(channel: channel);
      final result = await scheduler.schedule(
        reminderId: 1,
        categoryId: 1,
        title: 't',
        message: 'm',
        triggerAt: DateTime.now().add(const Duration(hours: 1)),
        hour: 9,
        minute: 0,
        recurrenceType: 'daily',
        recurrenceJson: '{}',
      );
      expect(result.error, 'unsupported');
      expect(log, isEmpty);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  group('Milestone 12 — pending notification expenses', () {
    test('getPendingNotificationExpenses parses native response', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'getPendingNotificationExpenses') {
              return [
                {
                  'idempotencyKey': 'notification-5-999',
                  'amountMinor': 25000,
                  'categoryId': 3,
                  'title': 'Breakfast',
                  'occurredAtMillis': 1700000000000,
                  'source': 'notification',
                  'isSynced': false,
                },
              ];
            }
            return null;
          });

      final scheduler = AndroidReminderScheduler(
        channel: channel,
        forceSupported: true,
      );
      final pending = await scheduler.getPendingNotificationExpenses();
      expect(pending, hasLength(1));
      expect(pending.first.idempotencyKey, 'notification-5-999');
      expect(pending.first.amountMinor, 25000);
      expect(pending.first.categoryId, 3);
      expect(pending.first.title, 'Breakfast');
    });

    test('markNotificationExpenseSynced invokes channel', () async {
      final scheduler = AndroidReminderScheduler(
        channel: channel,
        forceSupported: true,
      );
      await scheduler.markNotificationExpenseSynced('test-key');
      expect(log.last.method, 'markNotificationExpenseSynced');
      expect((log.last.arguments as Map)['idempotencyKey'], 'test-key');
    });

    test(
      'getPendingNotificationExpenses returns empty on unsupported platform',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        try {
          final scheduler = AndroidReminderScheduler(channel: channel);
          final pending = await scheduler.getPendingNotificationExpenses();
          expect(pending, isEmpty);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      },
    );

    test(
      'getPendingNotificationExpenses handles null/empty response',
      () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              if (call.method == 'getPendingNotificationExpenses') {
                return null;
              }
              return null;
            });

        final scheduler = AndroidReminderScheduler(
          channel: channel,
          forceSupported: true,
        );
        final pending = await scheduler.getPendingNotificationExpenses();
        expect(pending, isEmpty);
      },
    );
  });

  group('Milestone 12 — pending notification expenses', () {
    test('getPendingNotificationExpenses parses native response', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'getPendingNotificationExpenses') {
              return [
                {
                  'idempotencyKey': 'notification-5-999',
                  'amountMinor': 25000,
                  'categoryId': 3,
                  'title': 'Breakfast',
                  'occurredAtMillis': 1700000000000,
                  'source': 'notification',
                  'isSynced': false,
                },
              ];
            }
            return null;
          });

      final scheduler = AndroidReminderScheduler(
        channel: channel,
        forceSupported: true,
      );
      final pending = await scheduler.getPendingNotificationExpenses();
      expect(pending, hasLength(1));
      expect(pending.first.idempotencyKey, 'notification-5-999');
      expect(pending.first.amountMinor, 25000);
      expect(pending.first.categoryId, 3);
      expect(pending.first.title, 'Breakfast');
    });

    test('markNotificationExpenseSynced invokes channel', () async {
      final scheduler = AndroidReminderScheduler(
        channel: channel,
        forceSupported: true,
      );
      await scheduler.markNotificationExpenseSynced('test-key');
      expect(log.last.method, 'markNotificationExpenseSynced');
      expect((log.last.arguments as Map)['idempotencyKey'], 'test-key');
    });

    test(
      'getPendingNotificationExpenses returns empty on unsupported platform',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        try {
          final scheduler = AndroidReminderScheduler(channel: channel);
          final pending = await scheduler.getPendingNotificationExpenses();
          expect(pending, isEmpty);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      },
    );

    test(
      'getPendingNotificationExpenses handles null/empty response',
      () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              if (call.method == 'getPendingNotificationExpenses') {
                return null;
              }
              return null;
            });

        final scheduler = AndroidReminderScheduler(
          channel: channel,
          forceSupported: true,
        );
        final pending = await scheduler.getPendingNotificationExpenses();
        expect(pending, isEmpty);
      },
    );
  });

  group(
    'Milestone 13 — Reliability: Multi-reminder scheduling & isolation',
    () {
      test(
        'schedules multiple concurrent reminders with distinct arguments',
        () async {
          final scheduler = AndroidReminderScheduler(
            channel: channel,
            forceSupported: true,
          );

          final t1 = DateTime.utc(2030, 1, 1, 8, 0);
          final t2 = DateTime.utc(2030, 1, 1, 12, 30);
          final t3 = DateTime.utc(2030, 1, 1, 19, 0);

          await scheduler.schedule(
            reminderId: 101,
            categoryId: 1,
            title: 'Breakfast',
            message: 'Log morning meal',
            triggerAt: t1,
            hour: 8,
            minute: 0,
            recurrenceType: 'daily',
            recurrenceJson: '{}',
          );

          await scheduler.schedule(
            reminderId: 102,
            categoryId: 2,
            title: 'Lunch',
            message: 'Log afternoon meal',
            triggerAt: t2,
            hour: 12,
            minute: 30,
            recurrenceType: 'daily',
            recurrenceJson: '{}',
          );

          await scheduler.schedule(
            reminderId: 103,
            categoryId: 3,
            title: 'Dinner',
            message: 'Log evening meal',
            triggerAt: t3,
            hour: 19,
            minute: 0,
            recurrenceType: 'daily',
            recurrenceJson: '{}',
          );

          expect(log, hasLength(3));
          expect(log[0].arguments['reminderId'], 101);
          expect(log[1].arguments['reminderId'], 102);
          expect(log[2].arguments['reminderId'], 103);
          expect(log[0].arguments['title'], 'Breakfast');
          expect(log[1].arguments['title'], 'Lunch');
          expect(log[2].arguments['title'], 'Dinner');
        },
      );

      test('canceling a single reminder does not cancel others', () async {
        final scheduler = AndroidReminderScheduler(
          channel: channel,
          forceSupported: true,
        );

        await scheduler.cancel(102);

        expect(log.last.method, 'cancel');
        expect((log.last.arguments as Map)['reminderId'], 102);
      });

      test(
        'rescheduleAll batches all active reminders in single channel call',
        () async {
          final scheduler = AndroidReminderScheduler(
            channel: channel,
            forceSupported: true,
          );

          final schedules = [
            {
              'reminderId': 1,
              'categoryId': 1,
              'title': 'R1',
              'message': 'M1',
              'triggerAtMillis': 1000,
              'enabled': true,
              'hour': 9,
              'minute': 0,
              'recurrenceType': 'daily',
              'recurrenceJson': '{}',
            },
            {
              'reminderId': 2,
              'categoryId': 2,
              'title': 'R2',
              'message': 'M2',
              'triggerAtMillis': 2000,
              'enabled': true,
              'hour': 18,
              'minute': 0,
              'recurrenceType': 'weekly',
              'recurrenceJson': '{"weekdays":[1,5]}',
            },
          ];

          final count = await scheduler.rescheduleAll(schedules);
          expect(count, 2);
          expect(log.last.method, 'rescheduleAll');
          final passedList = (log.last.arguments as Map)['schedules'] as List;
          expect(passedList.length, 2);
        },
      );
    },
  );
}
