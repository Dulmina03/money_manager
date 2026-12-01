import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utilities/money.dart';

class BudgetRepository {
  BudgetRepository(this._db);

  final AppDatabase _db;

  Stream<List<Budget>> watchForMonth({required int year, required int month}) {
    return (_db.select(_db.budgets)
          ..where((t) => t.year.equals(year) & t.month.equals(month))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .watch();
  }

  Future<Budget?> getMonthlyTotal({required int year, required int month}) {
    return (_db.select(_db.budgets)..where(
          (t) =>
              t.year.equals(year) &
              t.month.equals(month) &
              t.categoryId.isNull(),
        ))
        .getSingleOrNull();
  }

  Future<Budget?> getCategoryBudget({
    required int year,
    required int month,
    required int categoryId,
  }) {
    return (_db.select(_db.budgets)..where(
          (t) =>
              t.year.equals(year) &
              t.month.equals(month) &
              t.categoryId.equals(categoryId),
        ))
        .getSingleOrNull();
  }

  Future<int> upsert({
    required int year,
    required int month,
    int? categoryId,
    required Money limit,
  }) async {
    if (year < 2000 || year > 2100) {
      throw ArgumentError('Year must be between 2000 and 2100');
    }
    if (month < 1 || month > 12) {
      throw ArgumentError('Month must be between 1 and 12');
    }
    if (limit.minorUnits <= 0) {
      throw ArgumentError('Budget limit must be positive');
    }

    final existing = categoryId == null
        ? await getMonthlyTotal(year: year, month: month)
        : await getCategoryBudget(
            year: year,
            month: month,
            categoryId: categoryId,
          );

    final now = DateTime.now().toUtc();
    if (existing != null) {
      await (_db.update(
        _db.budgets,
      )..where((t) => t.id.equals(existing.id))).write(
        BudgetsCompanion(
          limitMinor: Value(limit.minorUnits),
          updatedAt: Value(now),
        ),
      );
      return existing.id;
    }

    return _db
        .into(_db.budgets)
        .insert(
          BudgetsCompanion.insert(
            year: year,
            month: month,
            categoryId: Value(categoryId),
            limitMinor: limit.minorUnits,
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  Future<void> delete(int id) async {
    await (_db.delete(_db.budgets)..where((t) => t.id.equals(id))).go();
  }
}
