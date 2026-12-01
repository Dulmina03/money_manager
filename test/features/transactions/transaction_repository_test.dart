import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/database/app_database.dart';
import 'package:money_manager/core/utilities/money.dart';
import 'package:money_manager/features/categories/data/category_repository.dart';
import 'package:money_manager/features/reminders/data/android_reminder_scheduler.dart';
import 'package:money_manager/features/transactions/data/transaction_repository.dart';

void main() {
  late AppDatabase db;
  late CategoryRepository categories;
  late TransactionRepository transactions;

  setUp(() {
    db = AppDatabase.memory();
    categories = CategoryRepository(db);
    transactions = TransactionRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('rejects non-positive amounts', () async {
    final categoryId = (await categories.getByKind('expense')).first.id;
    expect(
      () => transactions.create(
        amount: Money.fromMinorUnits(0),
        type: 'expense',
        categoryId: categoryId,
        title: 'Invalid',
        occurredAt: DateTime.utc(2025, 1, 1),
      ),
      throwsArgumentError,
    );
  });

  test('edits and deletes a transaction', () async {
    final categoryId = (await categories.getByKind('expense')).first.id;
    final id = await transactions.create(
      amount: Money.fromMinorUnits(10000),
      type: 'expense',
      categoryId: categoryId,
      title: 'Lunch',
      occurredAt: DateTime.utc(2025, 2, 1, 12),
    );

    await transactions.update(
      id: id,
      amount: Money.fromMinorUnits(12500),
      type: 'expense',
      categoryId: categoryId,
      title: 'Lunch updated',
      occurredAt: DateTime.utc(2025, 2, 1, 13),
    );

    final updated = await transactions.getById(id);
    expect(updated?.amountMinor, 12500);
    expect(updated?.title, 'Lunch updated');

    await transactions.delete(id);
    expect(await transactions.getById(id), isNull);
  });

  test('getForMonth escapes SQLite LIKE wildcards in titleQuery', () async {
    final categoryId = (await categories.getByKind('expense')).first.id;
    await transactions.create(
      amount: Money.fromMinorUnits(10000),
      type: 'expense',
      categoryId: categoryId,
      title: 'Discount 50% off',
      occurredAt: DateTime(2025, 4, 5),
    );
    await transactions.create(
      amount: Money.fromMinorUnits(20000),
      type: 'expense',
      categoryId: categoryId,
      title: 'Discount 500',
      occurredAt: DateTime(2025, 4, 6),
    );
    await transactions.create(
      amount: Money.fromMinorUnits(15000),
      type: 'expense',
      categoryId: categoryId,
      title: 'item_1',
      occurredAt: DateTime(2025, 4, 7),
    );
    await transactions.create(
      amount: Money.fromMinorUnits(15000),
      type: 'expense',
      categoryId: categoryId,
      title: 'itemX1',
      occurredAt: DateTime(2025, 4, 8),
    );

    final percentMatches = await transactions.getForMonth(
      year: 2025,
      month: 4,
      titleQuery: '50%',
    );
    expect(percentMatches.map((t) => t.title), ['Discount 50% off']);

    final underscoreMatches = await transactions.getForMonth(
      year: 2025,
      month: 4,
      titleQuery: 'item_1',
    );
    expect(underscoreMatches.map((t) => t.title), ['item_1']);
  });

  test(
    'update rejects invalid transaction type and non-positive amounts',
    () async {
      final categoryId = (await categories.getByKind('expense')).first.id;
      final id = await transactions.create(
        amount: Money.fromMinorUnits(10000),
        type: 'expense',
        categoryId: categoryId,
        title: 'Lunch',
        occurredAt: DateTime.utc(2025, 2, 1, 12),
      );

      expect(
        () => transactions.update(
          id: id,
          amount: Money.fromMinorUnits(10000),
          type: 'transfer',
          categoryId: categoryId,
          title: 'Lunch',
          occurredAt: DateTime.utc(2025, 2, 1, 12),
        ),
        throwsArgumentError,
      );

      expect(
        () => transactions.update(
          id: id,
          amount: Money.fromMinorUnits(0),
          type: 'expense',
          categoryId: categoryId,
          title: 'Lunch',
          occurredAt: DateTime.utc(2025, 2, 1, 12),
        ),
        throwsArgumentError,
      );
    },
  );

  test(
    'update rejects invalid transaction type and non-positive amounts',
    () async {
      final categoryId = (await categories.getByKind('expense')).first.id;
      final id = await transactions.create(
        amount: Money.fromMinorUnits(10000),
        type: 'expense',
        categoryId: categoryId,
        title: 'Lunch',
        occurredAt: DateTime.utc(2025, 2, 1, 12),
      );

      expect(
        () => transactions.update(
          id: id,
          amount: Money.fromMinorUnits(10000),
          type: 'transfer',
          categoryId: categoryId,
          title: 'Lunch',
          occurredAt: DateTime.utc(2025, 2, 1, 12),
        ),
        throwsArgumentError,
      );

      expect(
        () => transactions.update(
          id: id,
          amount: Money.fromMinorUnits(0),
          type: 'expense',
          categoryId: categoryId,
          title: 'Lunch',
          occurredAt: DateTime.utc(2025, 2, 1, 12),
        ),
        throwsArgumentError,
      );
    },
  );

  test('income and expense balance math', () async {
    final expenseId = (await categories.getByKind('expense')).first.id;
    final incomeId = (await categories.getByKind('income')).first.id;

    await transactions.create(
      amount: Money.fromMinorUnits(100000),
      type: 'income',
      categoryId: incomeId,
      title: 'Salary',
      occurredAt: DateTime.utc(2025, 3, 1),
    );
    await transactions.create(
      amount: Money.fromMinorUnits(25000),
      type: 'expense',
      categoryId: expenseId,
      title: 'Food',
      occurredAt: DateTime.utc(2025, 3, 2),
    );

    final income = await transactions.sumForMonth(
      year: 2025,
      month: 3,
      type: 'income',
    );
    final expense = await transactions.sumForMonth(
      year: 2025,
      month: 3,
      type: 'expense',
    );

    expect(income.minorUnits - expense.minorUnits, 75000);
  });

  test('idempotencyKey prevents duplicate inserts', () async {
    final categoryId = (await categories.getByKind('expense')).first.id;
    const key = 'notification-1-100';

    final id1 = await transactions.create(
      amount: Money.fromMinorUnits(25000),
      type: 'expense',
      categoryId: categoryId,
      title: 'Breakfast',
      occurredAt: DateTime.utc(2025, 4, 1),
      source: 'notification',
      idempotencyKey: key,
    );

    // Second insert with same key returns existing id, not a new row.
    final id2 = await transactions.create(
      amount: Money.fromMinorUnits(99900),
      type: 'expense',
      categoryId: categoryId,
      title: 'Should be ignored',
      occurredAt: DateTime.utc(2025, 4, 1),
      source: 'notification',
      idempotencyKey: key,
    );

    expect(id2, id1);
    final total = await transactions.sumForMonth(
      year: 2025,
      month: 4,
      type: 'expense',
    );
    expect(total.minorUnits, 25000); // only 1 transaction
  });

  group('syncPendingNotificationExpenses', () {
    const channel = MethodChannel('com.dulmina.moneymanager/reminders');

    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
    });

    test('syncs pending expenses into Drift and marks them synced', () async {
      final categoryId = (await categories.getByKind('expense')).first.id;
      final markedSynced = <String>[];

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            switch (call.method) {
              case 'getPendingNotificationExpenses':
                return [
                  {
                    'idempotencyKey': 'notification-1-200',
                    'amountMinor': 25000,
                    'categoryId': categoryId,
                    'title': 'Breakfast',
                    'occurredAtMillis': DateTime.utc(
                      2025,
                      5,
                      1,
                    ).millisecondsSinceEpoch,
                    'source': 'notification',
                    'isSynced': false,
                  },
                  {
                    'idempotencyKey': 'notification-2-300',
                    'amountMinor': 15000,
                    'categoryId': categoryId,
                    'title': 'Transport',
                    'occurredAtMillis': DateTime.utc(
                      2025,
                      5,
                      2,
                    ).millisecondsSinceEpoch,
                    'source': 'notification',
                    'isSynced': false,
                  },
                ];
              case 'markNotificationExpenseSynced':
                markedSynced.add(call.arguments['idempotencyKey'] as String);
                return true;
              default:
                return null;
            }
          });

      final scheduler = AndroidReminderScheduler(
        channel: channel,
        forceSupported: true,
      );

      final count = await transactions.syncPendingNotificationExpenses(
        scheduler,
      );
      expect(count, 2);

      // Both expenses exist
      final total = await transactions.sumForMonth(
        year: 2025,
        month: 5,
        type: 'expense',
      );
      expect(total.minorUnits, 40000);

      // Both were marked synced
      expect(
        markedSynced,
        unorderedEquals(['notification-1-200', 'notification-2-300']),
      );

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('sync skips invalid entries (zero amount / empty key)', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            switch (call.method) {
              case 'getPendingNotificationExpenses':
                return [
                  {
                    'idempotencyKey': '',
                    'amountMinor': 1000,
                    'categoryId': 1,
                    'title': 'Empty key',
                    'occurredAtMillis': 100,
                    'source': 'notification',
                    'isSynced': false,
                  },
                  {
                    'idempotencyKey': 'valid-key',
                    'amountMinor': 0,
                    'categoryId': 1,
                    'title': 'Zero amount',
                    'occurredAtMillis': 200,
                    'source': 'notification',
                    'isSynced': false,
                  },
                ];
              case 'markNotificationExpenseSynced':
                return true;
              default:
                return null;
            }
          });

      final scheduler = AndroidReminderScheduler(
        channel: channel,
        forceSupported: true,
      );

      final count = await transactions.syncPendingNotificationExpenses(
        scheduler,
      );
      expect(count, 0);

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('sync is idempotent — re-running does not duplicate', () async {
      final categoryId = (await categories.getByKind('expense')).first.id;
      final syncedKeys = <String>[];

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            switch (call.method) {
              case 'getPendingNotificationExpenses':
                return [
                  {
                    'idempotencyKey': 'notification-dup-test',
                    'amountMinor': 50000,
                    'categoryId': categoryId,
                    'title': 'Dinner',
                    'occurredAtMillis': DateTime.utc(
                      2025,
                      6,
                      1,
                    ).millisecondsSinceEpoch,
                    'source': 'notification',
                    'isSynced': false,
                  },
                ];
              case 'markNotificationExpenseSynced':
                syncedKeys.add(call.arguments['idempotencyKey'] as String);
                return true;
              default:
                return null;
            }
          });

      final scheduler = AndroidReminderScheduler(
        channel: channel,
        forceSupported: true,
      );

      // Sync once
      await transactions.syncPendingNotificationExpenses(scheduler);
      // Sync again — same idempotency key
      await transactions.syncPendingNotificationExpenses(scheduler);

      final total = await transactions.sumForMonth(
        year: 2025,
        month: 6,
        type: 'expense',
      );
      expect(total.minorUnits, 50000); // exactly one transaction
      // markSynced was called in both sync passes
      expect(syncedKeys, everyElement('notification-dup-test'));

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });
  });

  test(
    'supports creating and updating transactions with empty title',
    () async {
      final expenseCatId = (await categories.getByKind('expense')).first.id;
      final incomeCatId = (await categories.getByKind('income')).first.id;

      // Create expense with empty title
      final expId = await transactions.create(
        amount: Money.fromMinorUnits(5000),
        type: 'expense',
        categoryId: expenseCatId,
        title: '',
        occurredAt: DateTime.utc(2025, 3, 1, 10),
      );
      final exp = await transactions.getById(expId);
      expect(exp, isNotNull);
      expect(exp!.title, '');

      // Create income with empty title
      final incId = await transactions.create(
        amount: Money.fromMinorUnits(150000),
        type: 'income',
        categoryId: incomeCatId,
        title: '   ',
        occurredAt: DateTime.utc(2025, 3, 1, 11),
      );
      final inc = await transactions.getById(incId);
      expect(inc, isNotNull);
      expect(inc!.title, '');

      // Update to empty title
      await transactions.update(
        id: expId,
        amount: Money.fromMinorUnits(6000),
        type: 'expense',
        categoryId: expenseCatId,
        title: '',
        occurredAt: DateTime.utc(2025, 3, 1, 10),
      );
      final updatedExp = await transactions.getById(expId);
      expect(updatedExp!.title, '');
    },
  );

  test(
    'supports creating and updating transactions with empty title',
    () async {
      final expenseCatId = (await categories.getByKind('expense')).first.id;
      final incomeCatId = (await categories.getByKind('income')).first.id;

      // Create expense with empty title
      final expId = await transactions.create(
        amount: Money.fromMinorUnits(5000),
        type: 'expense',
        categoryId: expenseCatId,
        title: '',
        occurredAt: DateTime.utc(2025, 3, 1, 10),
      );
      final exp = await transactions.getById(expId);
      expect(exp, isNotNull);
      expect(exp!.title, '');

      // Create income with empty title
      final incId = await transactions.create(
        amount: Money.fromMinorUnits(150000),
        type: 'income',
        categoryId: incomeCatId,
        title: '   ',
        occurredAt: DateTime.utc(2025, 3, 1, 11),
      );
      final inc = await transactions.getById(incId);
      expect(inc, isNotNull);
      expect(inc!.title, '');

      // Update to empty title
      await transactions.update(
        id: expId,
        amount: Money.fromMinorUnits(6000),
        type: 'expense',
        categoryId: expenseCatId,
        title: '',
        occurredAt: DateTime.utc(2025, 3, 1, 10),
      );
      final updatedExp = await transactions.getById(expId);
      expect(updatedExp!.title, '');
    },
  );

  group('PendingNotificationExpense', () {
    test('fromMap parses all fields', () {
      final exp = PendingNotificationExpense.fromMap({
        'idempotencyKey': 'k1',
        'amountMinor': 25000,
        'categoryId': 3,
        'title': 'Coffee',
        'occurredAtMillis': 1700000000000,
        'source': 'notification',
        'isSynced': false,
      });
      expect(exp.idempotencyKey, 'k1');
      expect(exp.amountMinor, 25000);
      expect(exp.categoryId, 3);
      expect(exp.title, 'Coffee');
      expect(exp.occurredAtMillis, 1700000000000);
      expect(exp.source, 'notification');
      expect(exp.isSynced, false);
    });

    test('fromMap uses defaults for missing fields', () {
      final exp = PendingNotificationExpense.fromMap({});
      expect(exp.idempotencyKey, '');
      expect(exp.amountMinor, 0);
      expect(exp.categoryId, 0);
      expect(exp.title, 'Expense');
      expect(exp.occurredAtMillis, 0);
      expect(exp.source, 'notification');
      expect(exp.isSynced, false);
    });
  });
}
