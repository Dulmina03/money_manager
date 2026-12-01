import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_manager/core/database/app_database.dart';
import 'package:money_manager/core/database/database_provider.dart';
import 'package:money_manager/core/theme/app_theme.dart';
import 'package:money_manager/core/utilities/money.dart';
import 'package:money_manager/features/budgets/data/budget_repository.dart';
import 'package:money_manager/features/budgets/presentation/budgets_screen.dart';

void main() {
  late AppDatabase db;
  late BudgetRepository repo;

  setUp(() {
    db = AppDatabase.memory();
    repo = BudgetRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('BudgetRepository validation', () {
    test('rejects invalid month, year, and non-positive limit', () async {
      expect(
        () => repo.upsert(
          year: 2025,
          month: 0,
          limit: Money.fromMinorUnits(10000),
        ),
        throwsArgumentError,
      );
      expect(
        () => repo.upsert(
          year: 2025,
          month: 13,
          limit: Money.fromMinorUnits(10000),
        ),
        throwsArgumentError,
      );
      expect(
        () => repo.upsert(
          year: 1999,
          month: 5,
          limit: Money.fromMinorUnits(10000),
        ),
        throwsArgumentError,
      );
      expect(
        () => repo.upsert(year: 2025, month: 5, limit: Money.fromMinorUnits(0)),
        throwsArgumentError,
      );
    });
  });

  group('BudgetsScreen widget tests', () {
    testWidgets('validates budget dialog inline, saves, and removes budget', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const BudgetsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('Previous month'), findsOneWidget);
      expect(find.byTooltip('Next month'), findsOneWidget);

      await tester.tap(find.text('Set monthly budget'));
      await tester.pumpAndSettle();

      // Invalid zero amount shows inline error without closing dialog.
      await tester.enterText(find.byType(TextField), '0');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid budget amount.'), findsOneWidget);

      // Valid amount saves and closes dialog.
      await tester.enterText(find.byType(TextField), '5000');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      final now = DateTime.now();
      final saved = await repo.getMonthlyTotal(
        year: now.year,
        month: now.month,
      );
      expect(saved?.limitMinor, 500000);

      // Reopen via Edit and remove budget.
      await tester.tap(find.text('Edit monthly budget'));
      await tester.pumpAndSettle();
      expect(find.text('Remove'), findsOneWidget);
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();

      final afterDelete = await repo.getMonthlyTotal(
        year: now.year,
        month: now.month,
      );
      expect(afterDelete, isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
  });
}
