import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_manager/core/database/app_database.dart';
import 'package:money_manager/core/database/database_provider.dart';
import 'package:money_manager/core/theme/app_theme.dart';
import 'package:money_manager/core/utilities/money.dart';
import 'package:money_manager/features/categories/data/category_repository.dart';
import 'package:money_manager/features/transactions/data/transaction_providers.dart';
import 'package:money_manager/features/transactions/data/transaction_repository.dart';
import 'package:money_manager/features/transactions/presentation/add_transaction_screen.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.memory();
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildTestApp({required Widget child}) {
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => context.push('/tx'),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
        GoRoute(path: '/tx', builder: (context, state) => child),
      ],
    );

    return ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    );
  }

  Future<void> openScreen(WidgetTester tester) async {
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  Finder mainScrollable() => find
      .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
      .first;

  Future<void> tapSaveExpense(WidgetTester tester) async {
    await tester.scrollUntilVisible(
      find.text('Save Expense'),
      200.0,
      scrollable: mainScrollable(),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Expense'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows inline errors for empty amount and missing category', (
    tester,
  ) async {
    await tester.pumpWidget(buildTestApp(child: const AddTransactionScreen()));
    await openScreen(tester);

    await tapSaveExpense(tester);

    expect(find.text('Enter an amount.'), findsOneWidget);
    expect(find.text('Please choose a category.'), findsOneWidget);
  });

  testWidgets('shows invalid amount error for zero or >2 decimals', (
    tester,
  ) async {
    await tester.pumpWidget(buildTestApp(child: const AddTransactionScreen()));
    await openScreen(tester);

    await tester.enterText(find.byType(TextField).first, '0');
    await tapSaveExpense(tester);

    expect(
      find.text('Enter a valid amount greater than zero (max 2 decimals).'),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(
      find.byType(TextField).first,
      -200.0,
      scrollable: mainScrollable(),
    );
    await tester.enterText(find.byType(TextField).first, '12.345');
    await tapSaveExpense(tester);

    expect(
      find.text('Enter a valid amount greater than zero (max 2 decimals).'),
      findsOneWidget,
    );
  });

  testWidgets('clears inline errors when user edits amount or switches type', (
    tester,
  ) async {
    await tester.pumpWidget(buildTestApp(child: const AddTransactionScreen()));
    await openScreen(tester);

    await tapSaveExpense(tester);

    expect(find.text('Enter an amount.'), findsOneWidget);
    expect(find.text('Please choose a category.'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byType(TextField).first,
      -200.0,
      scrollable: mainScrollable(),
    );
    await tester.enterText(find.byType(TextField).first, '250');
    await tester.pumpAndSettle();
    expect(find.text('Enter an amount.'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('Income'),
      -200.0,
      scrollable: mainScrollable(),
    );
    await tester.tap(find.text('Income'));
    await tester.pumpAndSettle();
    expect(find.text('Please choose a category.'), findsNothing);
  });

  testWidgets('creates an expense transaction and persists it to database', (
    tester,
  ) async {
    final categories = await CategoryRepository(db).getByKind('expense');
    final firstCat = categories.first;

    await tester.pumpWidget(
      buildTestApp(
        child: AddTransactionScreen(initialDate: DateTime(2025, 5, 10)),
      ),
    );
    await openScreen(tester);

    await tester.enterText(find.byType(TextField).first, '150.50');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Select category'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(firstCat.name));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(1), 'Coffee');
    await tester.pumpAndSettle();

    await tapSaveExpense(tester);

    final saved = await TransactionRepository(db)
        .getForMonth(year: 2025, month: 5);
    expect(saved, hasLength(1));
    expect(saved.first.amountMinor, 15050);
    expect(saved.first.title, 'Coffee');
    expect(saved.first.categoryId, firstCat.id);
    expect(saved.first.type, 'expense');
  });

  testWidgets('shows not-found state when editing missing transactionId', (
    tester,
  ) async {
    await tester.pumpWidget(
      buildTestApp(child: const AddTransactionScreen(transactionId: 99999)),
    );
    await openScreen(tester);

    expect(find.text('Transaction not found'), findsOneWidget);
    expect(
      find.text(
        'This transaction could not be found. It may have been deleted.',
      ),
      findsOneWidget,
    );
    expect(find.text('Go Back'), findsOneWidget);
  });

  testWidgets(
    'editing transaction updates database and invalidates month summary',
    (tester) async {
      final categories = await CategoryRepository(db).getByKind('expense');
      final cat = categories.first;
      final repo = TransactionRepository(db);
      final id = await repo.create(
        amount: Money.fromMinorUnits(10000),
        type: 'expense',
        categoryId: cat.id,
        title: 'Old Lunch',
        occurredAt: DateTime(2025, 3, 15, 12, 0),
      );

      late WidgetRef rootRef;
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => Consumer(
              builder: (context, ref, _) {
                rootRef = ref;
                // Prime the March 2025 summary provider before editing.
                ref.watch(monthSummaryProvider((year: 2025, month: 3)));
                return Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () => context.push('/tx'),
                      child: const Text('Open'),
                    ),
                  ),
                );
              },
            ),
          ),
          GoRoute(
            path: '/tx',
            builder: (context, state) =>
                AddTransactionScreen(transactionId: id),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final initialSummary = await rootRef.read(
        monthSummaryProvider((year: 2025, month: 3)).future,
      );
      expect(initialSummary.expense.minorUnits, 10000);

      await openScreen(tester);

      await tester.enterText(find.byType(TextField).first, '250.00');
      await tester.enterText(find.byType(TextField).at(1), 'New Lunch');
      await tester.pumpAndSettle();

      await tapSaveExpense(tester);

      final updated = await repo.getById(id);
      expect(updated?.amountMinor, 25000);
      expect(updated?.title, 'New Lunch');

      final refreshedSummary = await rootRef.read(
        monthSummaryProvider((year: 2025, month: 3)).future,
      );
      expect(refreshedSummary.expense.minorUnits, 25000);
    },
  );
}
