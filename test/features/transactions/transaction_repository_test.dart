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
}
