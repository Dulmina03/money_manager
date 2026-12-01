import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_manager/core/database/app_database.dart';
import 'package:money_manager/core/database/database_provider.dart';
import 'package:money_manager/core/theme/app_theme.dart';
import 'package:money_manager/core/utilities/money.dart';
import 'package:money_manager/features/categories/data/category_repository.dart';
import 'package:money_manager/features/transactions/data/transaction_repository.dart';
import 'package:money_manager/features/transactions/presentation/transactions_screen.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.memory();
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('search matches note/category and Clear filters resets state', (
    tester,
  ) async {
    final now = DateTime.now();
    final categories = await CategoryRepository(db).getByKind('expense');
    final firstCat = categories.first;
    await TransactionRepository(db).create(
      amount: Money.fromMinorUnits(15000),
      type: 'expense',
      categoryId: firstCat.id,
      title: 'Store Run',
      note: 'Bought apples',
      occurredAt: DateTime(now.year, now.month, 10, 12, 0),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const TransactionsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Store Run'), findsOneWidget);

    // Search by note.
    await tester.enterText(find.byType(TextField), 'apples');
    await tester.pumpAndSettle();
    expect(find.text('Store Run'), findsOneWidget);
    expect(find.byTooltip('Clear search'), findsOneWidget);

    // Clear search using suffix icon.
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Clear search'), findsNothing);

    // Search for non-existent term -> shows Clear filters button.
    await tester.enterText(find.byType(TextField), 'nonexistent-xyz');
    await tester.pumpAndSettle();
    expect(find.text('No matching transactions'), findsOneWidget);
    expect(find.text('Clear filters'), findsOneWidget);

    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    expect(find.text('Store Run'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
