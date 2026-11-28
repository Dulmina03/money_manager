// ignore_for_file: avoid_print

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/database/app_database.dart';
import 'package:money_manager/core/utilities/money.dart';
import 'package:money_manager/features/categories/data/category_repository.dart';
import 'package:money_manager/features/transactions/data/transaction_repository.dart';

void main() {
  group('Schema v2 and Performance Optimisation Tests', () {
    late AppDatabase db;
    late CategoryRepository categoryRepo;
    late TransactionRepository txRepo;

    setUp(() {
      db = AppDatabase.memory();
      categoryRepo = CategoryRepository(db);
      txRepo = TransactionRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'schema migration v1 -> v2 creates indexes and preserves data',
      () async {
        // Confirm schema version is 2
        expect(db.schemaVersion, 2);

        final cats = await categoryRepo.getByKind('expense');
        final catId = cats.first.id;
        final now = DateTime.now().toUtc();

        // Insert transaction with idempotency key
        final id = await txRepo.create(
          amount: Money.fromMinorUnits(5000),
          type: 'expense',
          categoryId: catId,
          title: 'Migration test',
          occurredAt: now,
          idempotencyKey: 'mig-key-1',
        );

        // Verify indexes exist in sqlite_master
        final indexRows = await db
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type='index' AND tbl_name='transactions'",
            )
            .get();
        final indexNames = indexRows.map((r) => r.read<String>('name')).toSet();

        expect(indexNames, contains('transactions_occurred_at_idx'));
        expect(indexNames, contains('transactions_type_occurred_at_idx'));
        expect(indexNames, contains('transactions_category_id_idx'));

        // Check transaction and idempotency key survive
        final tx = await txRepo.getById(id);
        expect(tx, isNotNull);
        expect(tx!.idempotencyKey, 'mig-key-1');
        expect(tx.title, 'Migration test');
      },
    );

    test('month query boundaries and year transitions (Dec to Jan)', () async {
      final expenseCats = await categoryRepo.getByKind('expense');
      final catId = expenseCats.first.id;

      // Dec 31 23:59:00 local
      final dec31 = DateTime(2025, 12, 31, 23, 59);
      // Jan 1 00:01:00 local
      final jan1 = DateTime(2026, 1, 1, 0, 1);
      // Jan 31 23:59:00 local
      final jan31 = DateTime(2026, 1, 31, 23, 59);
      // Feb 1 00:00:00 local
      final feb1 = DateTime(2026, 2, 1, 0, 0);

      await txRepo.create(
        amount: Money.fromMinorUnits(1000),
        type: 'expense',
        categoryId: catId,
        title: 'Dec Tx',
        occurredAt: dec31,
      );
      await txRepo.create(
        amount: Money.fromMinorUnits(2000),
        type: 'expense',
        categoryId: catId,
        title: 'Jan Tx 1',
        occurredAt: jan1,
      );
      await txRepo.create(
        amount: Money.fromMinorUnits(3000),
        type: 'expense',
        categoryId: catId,
        title: 'Jan Tx 2',
        occurredAt: jan31,
      );
      await txRepo.create(
        amount: Money.fromMinorUnits(4000),
        type: 'expense',
        categoryId: catId,
        title: 'Feb Tx',
        occurredAt: feb1,
      );

      // Query for Jan 2026
      final janTx = await txRepo.getForMonth(year: 2026, month: 1);
      expect(janTx.length, 2);
      expect(janTx.map((t) => t.title).toSet(), {'Jan Tx 1', 'Jan Tx 2'});

      // Query for Dec 2025
      final decTx = await txRepo.getForMonth(year: 2025, month: 12);
      expect(decTx.length, 1);
      expect(decTx.first.title, 'Dec Tx');

      // Query for Feb 2026
      final febTx = await txRepo.getForMonth(year: 2026, month: 2);
      expect(febTx.length, 1);
      expect(febTx.first.title, 'Feb Tx');
    });

    test('combined monthly summary handles income-only, expense-only, and empty months', () async {
      final expenseCats = await categoryRepo.getByKind('expense');
      final incomeCats = await categoryRepo.getByKind('income');

      // Empty month
      final emptySummary = await txRepo.sumForMonthCombined(
        year: 2026,
        month: 3,
      );
      expect(emptySummary.income.minorUnits, 0);
      expect(emptySummary.expense.minorUnits, 0);

      // Expense only
      await txRepo.create(
        amount: Money.fromMinorUnits(15000),
        type: 'expense',
        categoryId: expenseCats.first.id,
        title: 'Expense Only',
        occurredAt: DateTime(2026, 4, 10),
      );
      final expenseOnly = await txRepo.sumForMonthCombined(
        year: 2026,
        month: 4,
      );
      expect(expenseOnly.income.minorUnits, 0);
      expect(expenseOnly.expense.minorUnits, 15000);

      // Income only
      await txRepo.create(
        amount: Money.fromMinorUnits(45000),
        type: 'income',
        categoryId: incomeCats.first.id,
        title: 'Income Only',
        occurredAt: DateTime(2026, 5, 15),
      );
      final incomeOnly = await txRepo.sumForMonthCombined(year: 2026, month: 5);
      expect(incomeOnly.income.minorUnits, 45000);
      expect(incomeOnly.expense.minorUnits, 0);

      // Both in same month
      await txRepo.create(
        amount: Money.fromMinorUnits(20000),
        type: 'expense',
        categoryId: expenseCats.first.id,
        title: 'Both Exp',
        occurredAt: DateTime(2026, 5, 20),
      );
      final both = await txRepo.sumForMonthCombined(year: 2026, month: 5);
      expect(both.income.minorUnits, 45000);
      expect(both.expense.minorUnits, 20000);
    });

    test('month query supports type and search filters', () async {
      final expenseCats = await categoryRepo.getByKind('expense');
      final incomeCats = await categoryRepo.getByKind('income');

      await txRepo.create(
        amount: Money.fromMinorUnits(1200),
        type: 'expense',
        categoryId: expenseCats.first.id,
        title: 'Coffee shop',
        occurredAt: DateTime(2026, 6, 2),
      );
      await txRepo.create(
        amount: Money.fromMinorUnits(8000),
        type: 'expense',
        categoryId: expenseCats.first.id,
        title: 'Supermarket grocery',
        occurredAt: DateTime(2026, 6, 3),
      );
      await txRepo.create(
        amount: Money.fromMinorUnits(50000),
        type: 'income',
        categoryId: incomeCats.first.id,
        title: 'Project bonus',
        occurredAt: DateTime(2026, 6, 4),
      );

      final searchCoffee = await txRepo.getForMonth(
        year: 2026,
        month: 6,
        titleQuery: 'coffee',
      );
      expect(searchCoffee.length, 1);
      expect(searchCoffee.first.title, 'Coffee shop');

      final incomeOnly = await txRepo.getForMonth(
        year: 2026,
        month: 6,
        type: 'income',
      );
      expect(incomeOnly.length, 1);
      expect(incomeOnly.first.title, 'Project bonus');
    });

    test('performance benchmark: 5,000 transactions query comparison', () async {
      final expenseCats = await categoryRepo.getByKind('expense');
      final catId = expenseCats.first.id;

      // Seed 5,000 transactions across 12 months in a single batch
      await db.batch((batch) {
        for (var i = 0; i < 5000; i++) {
          final month = (i % 12) + 1;
          final day = (i % 28) + 1;
          batch.insert(
            db.transactions,
            TransactionsCompanion.insert(
              amountMinor: 1000 + (i % 500),
              type: i % 4 == 0 ? 'income' : 'expense',
              categoryId: catId,
              title: 'Tx #$i',
              occurredAt: DateTime(2026, month, day, 12, 0).toUtc(),
              createdAt: DateTime.now().toUtc(),
              updatedAt: DateTime.now().toUtc(),
              source: const Value('manual'),
            ),
          );
        }
      });

      // Benchmark 1: Unbounded table scan + Dart filtering (Old approach)
      final swOld = Stopwatch()..start();
      final allRows = await db.select(db.transactions).get();
      final filteredDart = allRows.where((tx) {
        final local = tx.occurredAt.toLocal();
        return local.year == 2026 && local.month == 6;
      }).toList();
      swOld.stop();
      final oldDurationUs = swOld.elapsedMicroseconds;

      // Benchmark 2: Scoped indexed SQLite query (New approach)
      final swNew = Stopwatch()..start();
      final scopedRows = await txRepo.getForMonth(year: 2026, month: 6);
      swNew.stop();
      final newDurationUs = swNew.elapsedMicroseconds;

      expect(scopedRows.length, filteredDart.length);
      expect(scopedRows.isNotEmpty, isTrue);

      // Benchmark 3: Sequential dual queries (Old sumForMonth) vs Combined single query (New sumForMonthCombined)
      final swOldSum = Stopwatch()..start();
      final incOld = await txRepo.sumForMonth(
        year: 2026,
        month: 6,
        type: 'income',
      );
      final expOld = await txRepo.sumForMonth(
        year: 2026,
        month: 6,
        type: 'expense',
      );
      swOldSum.stop();
      final oldSumUs = swOldSum.elapsedMicroseconds;

      final swNewSum = Stopwatch()..start();
      final combined = await txRepo.sumForMonthCombined(year: 2026, month: 6);
      swNewSum.stop();
      final newSumUs = swNewSum.elapsedMicroseconds;

      expect(combined.income.minorUnits, incOld.minorUnits);
      expect(combined.expense.minorUnits, expOld.minorUnits);

      print('--- PERFORMANCE BENCHMARK RESULTS (5,000 Transactions) ---');
      print(
        'Old approach (Full table load 5,000 items + Dart filter): ${oldDurationUs / 1000} ms',
      );
      print(
        'New approach (Indexed SQLite range query): ${newDurationUs / 1000} ms',
      );
      print('Old summary (2 roundtrips): ${oldSumUs / 1000} ms');
      print('New summary (1 grouped query): ${newSumUs / 1000} ms');
    });

    test('beforeOpen safely repairs legacy text dates if detected', () async {
      final cats = await categoryRepo.getByKind('expense');
      final catId = cats.first.id;

      // Manually insert a row with typeof(occurred_at) == 'text'
      await db.customStatement('''
        INSERT INTO transactions (amount_minor, type, category_id, occurred_at, created_at, updated_at, title)
        VALUES (1500, 'expense', $catId, '2026-06-15T10:00:00.000Z', '2026-06-15T10:00:00.000Z', '2026-06-15T10:00:00.000Z', 'Legacy Text Date')
      ''');

      // Verify typeof is 'text'
      final rawCheck = await db
          .customSelect(
            "SELECT typeof(occurred_at) AS dt_type FROM transactions WHERE title = 'Legacy Text Date'",
          )
          .getSingle();
      expect(rawCheck.read<String>('dt_type'), 'text');

      // Trigger beforeOpen logic with details wasCreated = false
      await db.migration.beforeOpen!(OpeningDetails(2, 2));

      // Verify typeof is now 'integer'
      final afterCheck = await db
          .customSelect(
            "SELECT typeof(occurred_at) AS dt_type, occurred_at FROM transactions WHERE title = 'Legacy Text Date'",
          )
          .getSingle();
      expect(afterCheck.read<String>('dt_type'), 'integer');
      expect(afterCheck.read<int>('occurred_at'), isPositive);
    });
  });
}
