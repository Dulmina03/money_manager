import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_manager/app/app.dart';
import 'package:money_manager/core/database/app_database.dart';
import 'package:money_manager/core/database/database_provider.dart';
import 'package:money_manager/core/utilities/money.dart';
import 'package:money_manager/features/categories/data/category_repository.dart';
import 'package:money_manager/features/transactions/data/transaction_repository.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.memory();
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets(
    'full shell navigation reflects seeded transactions across tabs',
    (tester) async {
      final catRepo = CategoryRepository(db);
      final txRepo = TransactionRepository(db);
      final expenseCat = (await catRepo.getByKind('expense')).first;
      final incomeCat = (await catRepo.getByKind('income')).first;
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 10, 0);

      await txRepo.create(
        amount: Money.fromMinorUnits(100000),
        type: 'income',
        categoryId: incomeCat.id,
        title: 'Monthly Salary',
        occurredAt: today,
      );
      await txRepo.create(
        amount: Money.fromMinorUnits(25000),
        type: 'expense',
        categoryId: expenseCat.id,
        title: 'Team Lunch',
        occurredAt: today,
      );

      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const MoneyManagerApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Home / Dashboard totals.
        expect(find.text('Rs. 1,000.00'), findsOneWidget);
        expect(find.text('Rs. 250.00'), findsOneWidget);
        expect(find.text('Rs. 750.00'), findsOneWidget);
        expect(find.text('On Track'), findsOneWidget);

        // Navigate to Transactions tab.
        await tester.tap(find.text('Transactions'));
        await tester.pumpAndSettle();
        expect(find.text('Monthly Salary'), findsOneWidget);
        expect(find.text('Team Lunch'), findsOneWidget);

        // Filter by title in Transactions.
        await tester.enterText(find.byType(TextField), 'Lunch');
        await tester.pumpAndSettle();
        expect(find.text('Team Lunch'), findsOneWidget);
        expect(find.text('Monthly Salary'), findsNothing);

        // Navigate to Reports tab.
        await tester.tap(find.text('Reports'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text('Category breakdown'), 200.0);
        expect(find.text('Category breakdown'), findsOneWidget);
        await tester.scrollUntilVisible(find.text(expenseCat.name), 200.0);
        expect(find.text(expenseCat.name), findsOneWidget);

        // Navigate to More tab.
        await tester.tap(find.text('More'));
        await tester.pumpAndSettle();
        expect(find.text('Categories'), findsOneWidget);
        expect(find.text('Budgets'), findsOneWidget);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }
    },
  );
}
