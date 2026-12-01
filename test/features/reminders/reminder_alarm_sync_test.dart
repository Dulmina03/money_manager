import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/database/app_database.dart';
import 'package:money_manager/features/categories/data/category_repository.dart';
import 'package:money_manager/features/reminders/data/android_reminder_scheduler.dart';
import 'package:money_manager/features/reminders/data/reminder_alarm_sync.dart';
import 'package:money_manager/features/reminders/data/reminder_repository.dart';
import 'package:money_manager/features/reminders/domain/recurrence.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.dulmina.moneymanager/reminders');
  late AppDatabase db;
  late ReminderRepository repo;
  late int categoryId;
  late List<MethodCall> calls;
  late bool failNextReschedule;

  setUp(() async {
    db = AppDatabase.memory();
    repo = ReminderRepository(db);
    categoryId = (await CategoryRepository(db).getByKind('expense')).first.id;
    calls = [];
    failNextReschedule = false;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          switch (call.method) {
            case 'schedule':
              final args = call.arguments as Map;
              return {
                'ok': true,
                'exact': true,
                'eventId': '${args['reminderId']}-${args['triggerAtMillis']}',
                'triggerAtMillis': args['triggerAtMillis'],
              };
            case 'cancel':
            case 'cancelAll':
              return true;
            case 'rescheduleAll':
              if (failNextReschedule) {
                failNextReschedule = false;
                throw PlatformException(code: 'alarm_error', message: 'boom');
              }
              final schedules = (call.arguments as Map)['schedules'] as List;
              return schedules.length;
            default:
              return null;
          }
        });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await db.close();
  });

  ReminderAlarmSync createSync() => ReminderAlarmSync(
    repository: repo,
    scheduler: AndroidReminderScheduler(channel: channel, forceSupported: true),
  );

  test('syncAll restores pending reminders, preserves IDs, and excludes disabled/expired/deleted', () async {
    final sync = createSync();

    final dailyId = await repo.create(
      title: 'Daily Coffee',
      message: 'Log coffee',
      categoryId: categoryId,
      hour: 9,
      minute: 30,
      recurrence: ReminderRecurrence(type: RecurrenceType.daily),
      isEnabled: true,
    );

    final futureOneTime = DateTime.now().add(const Duration(hours: 4));
    final oneTimeId = await repo.create(
      title: 'Rent',
      message: 'Pay rent',
      categoryId: categoryId,
      hour: futureOneTime.hour,
      minute: futureOneTime.minute,
      recurrence: ReminderRecurrence(type: RecurrenceType.oneTime),
      oneTimeAt: futureOneTime,
      isEnabled: true,
    );

    final disabledId = await repo.create(
      title: 'Disabled',
      message: 'Should stay off',
      categoryId: categoryId,
      hour: 10,
      minute: 0,
      recurrence: ReminderRecurrence(type: RecurrenceType.daily),
      isEnabled: false,
    );

    final expiredAt = DateTime.now().subtract(const Duration(hours: 2));
    final expiredId = await repo.create(
      title: 'Expired One-Time',
      message: 'Already passed',
      categoryId: categoryId,
      hour: expiredAt.hour,
      minute: expiredAt.minute,
      recurrence: ReminderRecurrence(type: RecurrenceType.oneTime),
      oneTimeAt: expiredAt,
      isEnabled: true,
    );

    final deletedId = await repo.create(
      title: 'To Delete',
      message: 'Delete me',
      categoryId: categoryId,
      hour: 12,
      minute: 0,
      recurrence: ReminderRecurrence(type: RecurrenceType.daily),
    );
    await repo.delete(deletedId);

    final count = await sync.syncAll();
    expect(count, 2);

    final cancelCalls = calls
        .where((c) => c.method == 'cancel')
        .map((c) => (c.arguments as Map)['reminderId'] as int)
        .toList();
    expect(cancelCalls, containsAll([disabledId, expiredId]));
    expect(cancelCalls, isNot(contains(dailyId)));
    expect(cancelCalls, isNot(contains(oneTimeId)));

    final reschedCall = calls.singleWhere((c) => c.method == 'rescheduleAll');
    final schedules = ((reschedCall.arguments as Map)['schedules'] as List)
        .cast<Map>();
    expect(schedules.map((s) => s['reminderId']).toSet(), {dailyId, oneTimeId});

    final expiredRow = await repo.getById(expiredId);
    expect(expiredRow?.nextScheduledAt, isNull);
  });

  test(
    'syncAll recalculates past recurring trigger and avoids duplicate entries',
    () async {
      final sync = createSync();
      final id = await repo.create(
        title: 'Lunch',
        message: 'Log lunch',
        categoryId: categoryId,
        hour: 13,
        minute: 0,
        recurrence: ReminderRecurrence(type: RecurrenceType.daily),
      );

      // Simulate stale past nextScheduledAt after device was off past trigger time.
      await repo.updateNextScheduledAt(
        id,
        DateTime.now().subtract(const Duration(hours: 3)),
      );

      final firstCount = await sync.syncAll();
      final secondCount = await sync.syncAll();
      expect(firstCount, 1);
      expect(secondCount, 1);

      final updated = await repo.getById(id);
      expect(
        updated!.nextScheduledAt!.toLocal().isAfter(DateTime.now()),
        isTrue,
      );

      final lastResched =
          calls.where((c) => c.method == 'rescheduleAll').last.arguments as Map;
      final schedules = (lastResched['schedules'] as List).cast<Map>();
      expect(schedules, hasLength(1));
      expect(schedules.single['reminderId'], id);
    },
  );

  test('syncAll handles invalid recurrenceJson safely without aborting valid reminders', () async {
    final sync = createSync();
    final validId = await repo.create(
      title: 'Valid',
      message: 'Keep working',
      categoryId: categoryId,
      hour: 20,
      minute: 0,
      recurrence: ReminderRecurrence(type: RecurrenceType.daily),
    );
    final corruptId = await repo.create(
      title: 'Corrupt',
      message: 'Bad json',
      categoryId: categoryId,
      hour: 21,
      minute: 0,
      recurrence: ReminderRecurrence(type: RecurrenceType.daily),
    );

    // Inject invalid recurrence JSON directly in DB and clear nextScheduledAt.
    await (db.update(db.reminders)..where((t) => t.id.equals(corruptId))).write(
      const RemindersCompanion(
        recurrenceJson: Value('{not-valid-json'),
        nextScheduledAt: Value(null),
      ),
    );

    final count = await sync.syncAll();
    expect(count, 2);

    final resched =
        (calls.singleWhere((c) => c.method == 'rescheduleAll').arguments
                as Map)['schedules']
            as List;
    final ids = resched.map((e) => (e as Map)['reminderId']).toSet();
    expect(ids, {validId, corruptId});
  });

  test('syncAll propagates failure and succeeds cleanly on retry', () async {
    final sync = createSync();
    await repo.create(
      title: 'Retryable',
      message: 'Check retry',
      categoryId: categoryId,
      hour: 18,
      minute: 0,
      recurrence: ReminderRecurrence(type: RecurrenceType.daily),
    );

    failNextReschedule = true;
    await expectLater(sync.syncAll(), throwsA(isA<PlatformException>()));

    final retryCount = await sync.syncAll();
    expect(retryCount, 1);
  });

  test('AndroidManifest declares boot/package-replace/timezone/exact-alarm receivers and permissions', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, contains('android.permission.RECEIVE_BOOT_COMPLETED'));
    expect(manifest, contains('android.permission.POST_NOTIFICATIONS'));
    expect(manifest, contains('android.permission.SCHEDULE_EXACT_ALARM'));
    expect(manifest, contains('android.intent.action.BOOT_COMPLETED'));
    expect(manifest, contains('android.intent.action.MY_PACKAGE_REPLACED'));
    expect(manifest, contains('android.intent.action.TIMEZONE_CHANGED'));
    expect(manifest, contains('android.intent.action.TIME_SET'));
    expect(manifest, contains('android.intent.action.QUICKBOOT_POWERON'));
    expect(
      manifest,
      contains(
        'android.app.action.SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED',
      ),
    );
    expect(manifest, contains('.BootCompletedReceiver'));
  });
}
