import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_manager/core/database/app_database.dart';
import 'package:money_manager/core/database/database_provider.dart';
import 'package:money_manager/core/theme/app_colors.dart';
import 'package:money_manager/core/theme/app_theme.dart';
import 'package:money_manager/core/utilities/money.dart';
import 'package:money_manager/features/reports/data/report_providers.dart';
import 'package:money_manager/features/reports/domain/report_breakdown.dart';
import 'package:money_manager/features/reports/presentation/reports_screen.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.memory();
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('renders empty state, tooltips, and tab switching', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(theme: AppTheme.light, home: const ReportsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Previous month'), findsOneWidget);
    expect(find.byTooltip('Next month'), findsOneWidget);
    expect(find.text('No expenses yet'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(SegmentedButton<int>),
        matching: find.text('Income'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No income yet'), findsOneWidget);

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
          monthlyReportSummaryProvider((year: now.year, month: now.month))
              .overrideWith((ref) {
                if (shouldFail) {
                  return AsyncValue.error(
                    StateError('Report load failed'),
                    StackTrace.current,
                  );
                }
                return AsyncValue.data(
                  ReportSummary(
                    income: Money.fromMinorUnits(0),
                    expense: Money.fromMinorUnits(0),
                    expenseBreakdown: const [],
                    incomeBreakdown: const [],
                  ),
                );
              }),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const ReportsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Could not load reports'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    shouldFail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Could not load reports'), findsNothing);
    expect(find.text('No expenses yet'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets(
    'donut chart uses contrast-aware labels, hides tiny labels until selected, and supports Dark mode',
    (tester) async {
      final now = DateTime.now();
      final summary = ReportSummary(
        income: Money.fromMinorUnits(0),
        expense: Money.fromMinorUnits(10000),
        expenseBreakdown: [
          CategorySpend(
            categoryId: 1,
            categoryName: 'Groceries',
            colorValue: 0xFF40DFB4, // Bright mint — needs dark label
            amount: Money.fromMinorUnits(9700),
            percent: 97.0,
          ),
          CategorySpend(
            categoryId: 2,
            categoryName: 'Fees',
            colorValue: 0xFF1E3A8A, // Deep blue — needs white label
            amount: Money.fromMinorUnits(300),
            percent: 3.0,
          ),
        ],
        incomeBreakdown: const [],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            monthlyReportSummaryProvider((year: now.year, month: now.month))
                .overrideWith((ref) => AsyncValue.data(summary)),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: ThemeMode.dark,
            home: const ReportsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      var chart = tester.widget<PieChart>(find.byType(PieChart));
      expect(chart.data.sections, hasLength(2));
      expect(chart.data.sections[0].titleStyle?.color, AppColors.textPrimary);
      expect(chart.data.sections[0].showTitle, isTrue);
      expect(chart.data.sections[1].titleStyle?.color, AppColors.onPrimary);
      expect(chart.data.sections[1].showTitle, isFalse);
      expect(chart.data.sections[0].borderSide.color, AppColors.darkCard);

      // Scroll to breakdown row for 'Fees' and tap to highlight
      await tester.scrollUntilVisible(find.text('Fees'), 200);
      await tester.ensureVisible(find.text('Fees'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fees'));
      await tester.pumpAndSettle();

      chart = tester.widget<PieChart>(find.byType(PieChart));
      expect(chart.data.sections[1].showTitle, isTrue);
      expect(chart.data.sections[1].radius, 60);
      expect(
        chart.data.sections[1].borderSide.color,
        AppColors.darkTextPrimary,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );
}
