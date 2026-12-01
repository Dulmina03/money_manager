import 'package:drift/native.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_manager/app/app.dart';
import 'package:money_manager/core/database/app_database.dart';
import 'package:money_manager/core/database/database_provider.dart';
import 'package:money_manager/core/theme/app_colors.dart';
import 'package:money_manager/core/theme/app_theme.dart';
import 'package:money_manager/core/theme/theme_mode_provider.dart';
import 'package:money_manager/core/utilities/money.dart';
import 'package:money_manager/features/categories/data/category_providers.dart';
import 'package:money_manager/features/reports/presentation/reports_screen.dart';
import 'package:money_manager/features/settings/presentation/settings_screen.dart';
import 'package:money_manager/features/transactions/data/transaction_providers.dart';

void main() {
  group('ThemeMode parsing & palette tokens', () {
    test('parseThemeMode defaults to system for null or invalid values', () {
      expect(parseThemeMode(null), ThemeMode.system);
      expect(parseThemeMode(''), ThemeMode.system);
      expect(parseThemeMode('unknown'), ThemeMode.system);
      expect(parseThemeMode('system'), ThemeMode.system);
      expect(parseThemeMode(' LIGHT '), ThemeMode.light);
      expect(parseThemeMode('Dark'), ThemeMode.dark);
    });

    test('AppTheme.light preserves Light Theme palette', () {
      final light = AppTheme.light;
      expect(light.brightness, Brightness.light);
      expect(light.scaffoldBackgroundColor, AppColors.background);
      expect(light.colorScheme.primary, AppColors.primary);
      expect(light.colorScheme.secondary, AppColors.mint);
      expect(light.cardTheme.color, AppColors.card);
    });

    test('AppTheme.dark applies approved Dark Theme palette', () {
      final dark = AppTheme.dark;
      expect(dark.brightness, Brightness.dark);
      expect(dark.scaffoldBackgroundColor, const Color(0xFF151827));
      expect(dark.cardTheme.color, const Color(0xFF202638));
      expect(dark.colorScheme.primary, const Color(0xFF7845EC));
      expect(dark.colorScheme.secondary, const Color(0xFF40DFB4));
      final ext = dark.extension<AppThemeColors>()!;
      expect(ext.background, const Color(0xFF151827));
      expect(ext.card, const Color(0xFF202638));
      expect(ext.incomeText, const Color(0xFF40DFB4));
      expect(dark.popupMenuTheme.color, ext.card);
      expect(dark.datePickerTheme.backgroundColor, ext.card);
      expect(dark.timePickerTheme.backgroundColor, ext.card);
      expect(dark.listTileTheme.textColor, ext.textPrimary);
      expect(dark.switchTheme.thumbColor?.resolve({}), ext.textSecondary);
      expect(
        dark.inputDecorationTheme.focusedBorder?.borderSide.color,
        ext.primaryAccent,
      );
    });
  });

  group('ThemeMode persistence with AppDatabase', () {
    test(
      'persists theme mode and restores across ProviderContainer recreation',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final container1 = ProviderContainer(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
        );
        addTearDown(container1.dispose);

        expect(container1.read(themeModeProvider), ThemeMode.system);
        await container1
            .read(themeModeProvider.notifier)
            .setThemeMode(ThemeMode.dark);
        expect(container1.read(themeModeProvider), ThemeMode.dark);

        final restored = await loadPersistedThemeMode(db);
        expect(restored, ThemeMode.dark);

        final container2 = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            initialThemeModeProvider.overrideWithValue(restored),
          ],
        );
        addTearDown(container2.dispose);
        expect(container2.read(themeModeProvider), ThemeMode.dark);
      },
    );

    test(
      'invalid persisted theme value falls back safely to ThemeMode.system',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        await db
            .into(db.appSettings)
            .insertOnConflictUpdate(
              AppSettingsCompanion.insert(
                key: themeModeSettingsKey,
                value: 'corrupted_theme_value',
              ),
            );

        final loaded = await loadPersistedThemeMode(db);
        expect(loaded, ThemeMode.system);
      },
    );
  });

  group('Theme widget & report chart integration', () {
    testWidgets('MoneyManagerApp switches between System, Light, and Dark', (
      tester,
    ) async {
      final now = DateTime.now();
      final db = AppDatabase(NativeDatabase.memory());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            allCategoriesProvider.overrideWith(
              (ref) => Stream<List<Category>>.value(const []),
            ),
            monthSummaryProvider((year: now.year, month: now.month))
                .overrideWith(
                  (ref) async => MonthSummary(
                    income: Money.fromMinorUnits(0),
                    expense: Money.fromMinorUnits(0),
                  ),
                ),
            recentTransactionsProvider.overrideWith(
              (ref) => Stream<List<Transaction>>.value(const []),
            ),
          ],
          child: const MoneyManagerApp(),
        ),
      );
      await tester.pumpAndSettle();

      MaterialApp app() => tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app().themeMode, ThemeMode.system);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(MoneyManagerApp)),
      );
      await container
          .read(themeModeProvider.notifier)
          .setThemeMode(ThemeMode.dark);
      await tester.pumpAndSettle();
      expect(app().themeMode, ThemeMode.dark);

      await container
          .read(themeModeProvider.notifier)
          .setThemeMode(ThemeMode.light);
      await tester.pumpAndSettle();
      expect(app().themeMode, ThemeMode.light);

      await db.close();
    });

    testWidgets('SettingsScreen theme picker updates and persists selection', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            home: const SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Theme'), findsOneWidget);
      expect(find.text('System default'), findsOneWidget);

      await tester.tap(find.text('Theme'));
      await tester.pumpAndSettle();

      expect(find.text('Choose theme'), findsOneWidget);
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();

      expect(find.text('Dark'), findsOneWidget);
      expect(await loadPersistedThemeMode(db), ThemeMode.dark);

      await db.close();
    });

    testWidgets(
      'ReportsScreen preserves distinct category colors in Dark theme',
      (tester) async {
        final now = DateTime.now();
        final cat1 = Category(
          id: 1,
          name: 'Food',
          kind: 'expense',
          iconName: 'restaurant',
          colorValue: 0xFFEF4444,
          sortOrder: 0,
          isArchived: false,
          isDefault: true,
          createdAt: now,
          updatedAt: now,
        );
        final cat2 = Category(
          id: 2,
          name: 'Transport',
          kind: 'expense',
          iconName: 'directions_car',
          colorValue: 0xFF3B82F6,
          sortOrder: 1,
          isArchived: false,
          isDefault: true,
          createdAt: now,
          updatedAt: now,
        );
        final tx1 = Transaction(
          id: 1,
          amountMinor: 10000,
          type: 'expense',
          categoryId: 1,
          title: 'Lunch',
          occurredAt: now.toUtc(),
          createdAt: now.toUtc(),
          updatedAt: now.toUtc(),
          source: 'manual',
        );
        final tx2 = Transaction(
          id: 2,
          amountMinor: 20000,
          type: 'expense',
          categoryId: 2,
          title: 'Bus',
          occurredAt: now.toUtc(),
          createdAt: now.toUtc(),
          updatedAt: now.toUtc(),
          source: 'manual',
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              monthTransactionsProvider((year: now.year, month: now.month))
                  .overrideWith((ref) => Stream.value([tx1, tx2])),
              expenseCategoriesProvider.overrideWith(
                (ref) => Stream.value([cat1, cat2]),
              ),
              incomeCategoriesProvider.overrideWith(
                (ref) => Stream.value(const <Category>[]),
              ),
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

        final pieChart = tester.widget<PieChart>(find.byType(PieChart));
        final colors = pieChart.data.sections.map((s) => s.color).toList();
        expect(
          colors,
          containsAll([const Color(0xFFEF4444), const Color(0xFF3B82F6)]),
        );
        expect(colors.toSet().length, 2);
      },
    );
  });
}
