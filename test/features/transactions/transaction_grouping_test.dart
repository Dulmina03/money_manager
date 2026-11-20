import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/database/app_database.dart';
import 'package:money_manager/features/transactions/domain/transaction_grouping.dart';

Transaction _tx({
  required int id,
  required String title,
  required String type,
  required int amountMinor,
  required DateTime occurredAt,
}) {
  return Transaction(
    id: id,
    amountMinor: amountMinor,
    type: type,
    categoryId: 1,
    title: title,
    note: null,
    occurredAt: occurredAt,
    createdAt: occurredAt,
    updatedAt: occurredAt,
    source: 'manual',
    idempotencyKey: null,
  );
}

void main() {
  test('groups by local day newest first', () {
    final items = [
      _tx(
        id: 1,
        title: 'A',
        type: 'expense',
        amountMinor: 1000,
        occurredAt: DateTime(2025, 1, 20, 9).toUtc(),
      ),
      _tx(
        id: 2,
        title: 'B',
        type: 'expense',
        amountMinor: 2000,
        occurredAt: DateTime(2025, 1, 21, 10).toUtc(),
      ),
      _tx(
        id: 3,
        title: 'C',
        type: 'income',
        amountMinor: 5000,
        occurredAt: DateTime(2025, 1, 21, 12).toUtc(),
      ),
    ];

    final groups = groupTransactionsByDay(items);
    expect(groups.length, 2);
    expect(groups.first.day.day, 21);
    expect(groups.first.transactions.length, 2);
    expect(groups.first.expenseTotal.minorUnits, 2000);
    expect(groups.first.incomeTotal.minorUnits, 5000);
  });

  test('filters by type, title and month', () {
    final items = [
      _tx(
        id: 1,
        title: 'Breakfast',
        type: 'expense',
        amountMinor: 25000,
        occurredAt: DateTime(2025, 1, 20).toUtc(),
      ),
      _tx(
        id: 2,
        title: 'Salary',
        type: 'income',
        amountMinor: 100000,
        occurredAt: DateTime(2025, 1, 1).toUtc(),
      ),
      _tx(
        id: 3,
        title: 'Breakfast Feb',
        type: 'expense',
        amountMinor: 30000,
        occurredAt: DateTime(2025, 2, 1).toUtc(),
      ),
    ];

    final filtered = filterTransactions(
      transactions: items,
      type: 'expense',
      titleQuery: 'break',
      year: 2025,
      month: 1,
    );

    expect(filtered.length, 1);
    expect(filtered.single.title, 'Breakfast');
    expect(sumByType(filtered, 'expense').minorUnits, 25000);
  });
}
