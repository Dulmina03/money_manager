import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/database/app_database.dart';
import 'package:money_manager/features/reports/domain/report_breakdown.dart';

Transaction _tx({
  required int id,
  required String type,
  required int categoryId,
  required int amountMinor,
}) {
  final at = DateTime.utc(2025, 1, 10);
  return Transaction(
    id: id,
    amountMinor: amountMinor,
    type: type,
    categoryId: categoryId,
    title: 't$id',
    note: null,
    occurredAt: at,
    createdAt: at,
    updatedAt: at,
    source: 'manual',
    idempotencyKey: null,
  );
}

Category _cat(int id, String name, int color) {
  final at = DateTime.utc(2025, 1, 1);
  return Category(
    id: id,
    name: name,
    kind: 'expense',
    iconName: 'label',
    colorValue: color,
    sortOrder: 0,
    isArchived: false,
    isDefault: true,
    createdAt: at,
    updatedAt: at,
  );
}

void main() {
  test('builds category percents that sum to ~100 for expenses', () {
    final summary = buildReportSummary(
      transactions: [
        _tx(id: 1, type: 'expense', categoryId: 1, amountMinor: 7000),
        _tx(id: 2, type: 'expense', categoryId: 2, amountMinor: 3000),
        _tx(id: 3, type: 'income', categoryId: 3, amountMinor: 20000),
      ],
      categoriesById: {
        1: _cat(1, 'Food', 0xFF7845EC),
        2: _cat(2, 'Transport', 0xFF40DFB4),
        3: _cat(3, 'Salary', 0xFF40DFB4),
      },
    );

    expect(summary.expense.minorUnits, 10000);
    expect(summary.income.minorUnits, 20000);
    expect(summary.net.minorUnits, 10000);
    expect(summary.expenseBreakdown.length, 2);
    expect(summary.expenseBreakdown.first.categoryName, 'Food');
    expect(summary.expenseBreakdown.first.percent, 70);
    final percentSum = summary.expenseBreakdown.fold<double>(
      0,
      (sum, item) => sum + item.percent,
    );
    expect(percentSum, closeTo(100, 0.01));
  });

  test('handles empty transactions and unknown categories safely', () {
    final empty = buildReportSummary(
      transactions: const [],
      categoriesById: const {},
    );
    expect(empty.income.minorUnits, 0);
    expect(empty.expense.minorUnits, 0);
    expect(empty.net.minorUnits, 0);
    expect(empty.expenseBreakdown, isEmpty);
    expect(empty.incomeBreakdown, isEmpty);

    final unknownOnly = buildReportSummary(
      transactions: [
        _tx(id: 1, type: 'expense', categoryId: 999, amountMinor: 5000),
      ],
      categoriesById: const {},
    );
    expect(unknownOnly.expenseBreakdown.single.categoryName, 'Unknown');
    expect(unknownOnly.expenseBreakdown.single.percent, 100);
  });
}
