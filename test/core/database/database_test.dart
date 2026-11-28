import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/database/app_database.dart';
import 'package:money_manager/core/utilities/money.dart';
import 'package:money_manager/features/categories/data/category_repository.dart';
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

  test('seeds default expense and income categories', () async {
    final expense = await categories.getByKind('expense');
    final income = await categories.getByKind('income');

    expect(expense, isNotEmpty);
    expect(income, isNotEmpty);
    expect(expense.every((c) => c.isDefault), isTrue);
    expect(income.every((c) => c.isDefault), isTrue);
  });

  test('creates expense and computes monthly total exactly', () async {
    final expenseCats = await categories.getByKind('expense');
    final categoryId = expenseCats.first.id;
    final occurred = DateTime.utc(2025, 1, 20, 9);

    await transactions.create(
      amount: Money.fromMinorUnits(25000),
      type: 'expense',
      categoryId: categoryId,
      title: 'Breakfast',
      occurredAt: occurred,
    );
    await transactions.create(
      amount: Money.fromMinorUnits(15050),
      type: 'expense',
      categoryId: categoryId,
      title: 'Snack',
      occurredAt: occurred.add(const Duration(hours: 2)),
    );

    final total = await transactions.sumForMonth(
      year: 2025,
      month: 1,
      type: 'expense',
    );
    expect(total.minorUnits, 40050);
    expect(total.format(), 'Rs. 400.50');
  });

  test('idempotency key prevents duplicate notification inserts', () async {
    final expenseCats = await categories.getByKind('expense');
    final categoryId = expenseCats.first.id;
    final key = 'notif-event-1';

    final firstId = await transactions.create(
      amount: Money.fromMinorUnits(25000),
      type: 'expense',
      categoryId: categoryId,
      title: 'Breakfast',
      occurredAt: DateTime.utc(2025, 1, 20, 9),
      source: 'notification',
      idempotencyKey: key,
    );
    final secondId = await transactions.create(
      amount: Money.fromMinorUnits(25000),
      type: 'expense',
      categoryId: categoryId,
      title: 'Breakfast',
      occurredAt: DateTime.utc(2025, 1, 20, 9),
      source: 'notification',
      idempotencyKey: key,
    );

    expect(firstId, secondId);
    final rows = await db.select(db.transactions).get();
    expect(rows.length, 1);
  });

  test('archiving category keeps historical transactions', () async {
    final expenseCats = await categories.getByKind('expense');
    final category = expenseCats.first;

    await transactions.create(
      amount: Money.fromMinorUnits(10000),
      type: 'expense',
      categoryId: category.id,
      title: 'Old purchase',
      occurredAt: DateTime.utc(2025, 1, 10),
    );

    await categories.archive(category.id);
    final active = await categories.getByKind('expense');
    expect(active.any((c) => c.id == category.id), isFalse);

    final rows = await db.select(db.transactions).get();
    expect(rows.single.categoryId, category.id);
    final archived = await categories.getById(category.id);
    expect(archived?.isArchived, isTrue);
  });

  test('rename category preserves linked transactions', () async {
    final expenseCats = await categories.getByKind('expense');
    final category = expenseCats.first;

    await transactions.create(
      amount: Money.fromMinorUnits(5000),
      type: 'expense',
      categoryId: category.id,
      title: 'Coffee',
      occurredAt: DateTime.utc(2025, 1, 11),
    );

    await categories.rename(category.id, 'Food Renamed');
    final updated = await categories.getById(category.id);
    expect(updated?.name, 'Food Renamed');

    final rows = await db.select(db.transactions).get();
    expect(rows.single.categoryId, category.id);
  });

  test(
    'beforeOpen migration repairs ISO string dates written by native store',
    () async {
      // Simulate legacy/corrupted row directly inserted with text dates
      await db.customStatement('''
      INSERT INTO transactions (
        amount_minor, type, category_id, title, occurred_at, created_at, updated_at, source, idempotency_key
      ) VALUES (
        25000, 'expense', 1, 'Corrupted Breakfast', '2026-11-20T14:00:00.000Z', '2026-11-20T14:00:00.000Z', '2026-11-20T14:00:00.000Z', 'notification', 'repair-test-key'
      )
    ''');

      // Run the repair query as executed in beforeOpen
      await db.customStatement('''
      UPDATE transactions
      SET occurred_at = CAST(strftime('%s', occurred_at) AS INTEGER),
          created_at  = CAST(strftime('%s', created_at)  AS INTEGER),
          updated_at  = CAST(strftime('%s', updated_at)  AS INTEGER)
      WHERE typeof(occurred_at) = 'text'
    ''');

      // Reading the row back via Drift must now succeed without FormatException
      final txn = await (db.select(
        db.transactions,
      )..where((t) => t.idempotencyKey.equals('repair-test-key'))).getSingle();
      expect(txn.title, 'Corrupted Breakfast');
      expect(txn.amountMinor, 25000);
      expect(txn.occurredAt.year, 2026);
    },
  );
}
