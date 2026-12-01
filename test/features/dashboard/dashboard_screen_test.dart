import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_manager/core/database/app_database.dart';
import 'package:money_manager/core/database/database_provider.dart';
import 'package:money_manager/core/theme/app_theme.dart';
import 'package:money_manager/core/utilities/money.dart';
import 'package:money_manager/features/categories/data/category_repository.dart';
import 'package:money_manager/features/dashboard/presentation/dashboard_screen.dart';
import 'package:money_manager/features/transactions/data/transaction_providers.dart';
import 'package:money_manager/features/transactions/data/transaction_repository.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.memory();
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('renders zero-data state cleanly', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const DashboardScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('On Track'), findsOneWidget);
    expect(
      find.text('Add income and expenses to see your monthly balance.'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text(
        'No transactions yet. Tap + to add your first expense or income.',
      ),
      200.0,
    );
    expect(
      find.text(
        'No transactions yet. Tap + to add your first expense or income.',
      ),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('error state shows Retry button and recovers on retry', (
    tester,
  ) async {
    final now = DateTime.now();
    var shouldFail = true;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          monthSummaryProvider((year: now.year, month: now.month))
              .overrideWith((ref) async {
                if (shouldFail) {
                  throw StateError('Simulated failure');
                }
                return MonthSummary(
                  income: Money.fromMinorUnits(50000),
                  expense: Money.fromMinorUnits(20000),
                );
              }),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const DashboardScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Could not load totals.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    shouldFail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Could not load totals.'), findsNothing);
    expect(find.text('Rs. 300.00'), findsOneWidget);
    expect(find.text('On Track'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  test('sumForMonthCombined isolates year-end boundary accurately', () async {
    final expId = (await CategoryRepository(db).getByKind('expense')).first.id;
    final repo = TransactionRepository(db);

    await repo.create(
      amount: Money.fromMinorUnits(10000),
      type: 'expense',
      categoryId: expId,
      title: 'Dec 31',
      occurredAt: DateTime(2025, 12, 31, 23, 59),
    );
    await repo.create(
      amount: Money.fromMinorUnits(25000),
      type: 'expense',
      categoryId: expId,
      title: 'Jan 1',
      occurredAt: DateTime(2026, 1, 1, 0, 0),
    );

    final dec = await repo.sumForMonthCombined(year: 2025, month: 12);
    final jan = await repo.sumForMonthCombined(year: 2026, month: 1);

    expect(dec.expense.minorUnits, 10000);
    expect(jan.expense.minorUnits, 25000);
  });
}
