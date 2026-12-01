import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/database/app_database.dart';
import 'package:money_manager/core/database/database_provider.dart';
import 'package:money_manager/core/utilities/money.dart';
import 'package:money_manager/features/categories/data/category_providers.dart';
import 'package:money_manager/features/categories/data/category_repository.dart';
import 'package:money_manager/features/reports/domain/report_breakdown.dart';
import 'package:money_manager/features/transactions/data/transaction_repository.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.memory();
  });

  tearDown(() async {
    await db.close();
  });

  test('categoriesByIdProvider retains archived categories for historical transactions while active pickers exclude them', () async {
    final catRepo = CategoryRepository(db);
    final txRepo = TransactionRepository(db);
    final customId = await catRepo.create(
      name: 'Legacy Travel',
      kind: 'expense',
      iconName: 'label',
      colorValue: 0xFF7845EC,
    );

    await txRepo.create(
      amount: Money.fromMinorUnits(50000),
      type: 'expense',
      categoryId: customId,
      title: 'Train ticket',
      occurredAt: DateTime(2025, 6, 15).toUtc(),
    );

    await catRepo.archive(customId);

    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    // Keep stream providers listened while awaiting their emissions.
    final sub1 = container.listen(expenseCategoriesProvider, (_, _) {});
    final sub2 = container.listen(allCategoriesWithArchivedProvider, (_, _) {});
    addTearDown(sub1.close);
    addTearDown(sub2.close);

    final activeExpense = await container.read(
      expenseCategoriesProvider.future,
    );
    await container.read(allCategoriesWithArchivedProvider.future);
    final byId = container.read(categoriesByIdProvider);

    expect(activeExpense.any((c) => c.id == customId), isFalse);
    expect(byId[customId]?.name, 'Legacy Travel');

    final txs = await txRepo.getForMonth(year: 2025, month: 6);
    final summary = buildReportSummary(transactions: txs, categoriesById: byId);
    expect(summary.expenseBreakdown.single.categoryName, 'Legacy Travel');
  });
}
