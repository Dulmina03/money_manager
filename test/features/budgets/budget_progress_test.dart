import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/database/app_database.dart';
import 'package:money_manager/core/utilities/money.dart';
import 'package:money_manager/features/budgets/data/budget_repository.dart';
import 'package:money_manager/features/budgets/domain/budget_progress.dart';

void main() {
  group('BudgetProgress', () {
    test('computes remaining and utilization', () {
      final progress = BudgetProgress(
        limit: Money.fromMinorUnits(100000),
        spent: Money.fromMinorUnits(56000),
      );
      expect(progress.remaining.minorUnits, 44000);
      expect(progress.utilizationPercent, closeTo(56, 0.01));
      expect(progress.status, BudgetStatus.ok);
    });

    test('warns near limit and flags exceeded', () {
      expect(
        BudgetProgress(
          limit: Money.fromMinorUnits(10000),
          spent: Money.fromMinorUnits(8500),
        ).status,
        BudgetStatus.warning,
      );
      expect(
        BudgetProgress(
          limit: Money.fromMinorUnits(10000),
          spent: Money.fromMinorUnits(12000),
        ).status,
        BudgetStatus.exceeded,
      );
      expect(
        BudgetProgress(
          limit: Money.fromMinorUnits(10000),
          spent: Money.fromMinorUnits(12000),
        ).exceededBy.minorUnits,
        2000,
      );
      expect(
        BudgetProgress(
          limit: Money.fromMinorUnits(10000),
          spent: Money.fromMinorUnits(8500),
        ).exceededBy.minorUnits,
        0,
      );
    });

    test('empty budget with zero limit stays ok when no spend', () {
      final progress = BudgetProgress(
        limit: Money.fromMinorUnits(0),
        spent: Money.fromMinorUnits(0),
      );
      expect(progress.utilization, 0);
      expect(progress.status, BudgetStatus.ok);
    });
  });

  group('BudgetRepository', () {
    late AppDatabase db;
    late BudgetRepository repo;

    setUp(() {
      db = AppDatabase.memory();
      repo = BudgetRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('upserts monthly and category budgets', () async {
      final monthlyId = await repo.upsert(
        year: 2025,
        month: 1,
        limit: Money.fromMinorUnits(5000000),
      );
      final again = await repo.upsert(
        year: 2025,
        month: 1,
        limit: Money.fromMinorUnits(6000000),
      );
      expect(again, monthlyId);

      final categoryId = (await db.select(db.categories).get()).first.id;
      await repo.upsert(
        year: 2025,
        month: 1,
        categoryId: categoryId,
        limit: Money.fromMinorUnits(300000),
      );

      final rows = await repo.watchForMonth(year: 2025, month: 1).first;
      expect(rows.length, 2);
      expect(rows.firstWhere((b) => b.categoryId == null).limitMinor, 6000000);
    });
  });
}
