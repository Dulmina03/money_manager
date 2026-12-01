import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_manager/core/database/app_database.dart';
import 'package:money_manager/core/database/database_provider.dart';
import 'package:money_manager/core/theme/app_theme.dart';
import 'package:money_manager/features/categories/data/category_repository.dart';
import 'package:money_manager/features/categories/presentation/categories_screen.dart';

void main() {
  late AppDatabase db;
  late CategoryRepository repo;

  setUp(() {
    db = AppDatabase.memory();
    repo = CategoryRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('CategoryRepository integrity', () {
    test('rejects empty name and invalid kind on create', () async {
      expect(
        () => repo.create(
          name: '   ',
          kind: 'expense',
          iconName: 'label',
          colorValue: 0xFF000000,
        ),
        throwsArgumentError,
      );
      expect(
        () => repo.create(
          name: 'Custom',
          kind: 'transfer',
          iconName: 'label',
          colorValue: 0xFF000000,
        ),
        throwsArgumentError,
      );
    });

    test(
      'rejects duplicate category names within same kind (case-insensitive)',
      () async {
        await repo.create(
          name: 'Coffee',
          kind: 'expense',
          iconName: 'label',
          colorValue: 0xFF000000,
        );
        expect(
          () => repo.create(
            name: '  coffee ',
            kind: 'expense',
            iconName: 'label',
            colorValue: 0xFF000000,
          ),
          throwsArgumentError,
        );

        // Same name in different kind is allowed.
        final incomeId = await repo.create(
          name: 'Coffee',
          kind: 'income',
          iconName: 'label',
          colorValue: 0xFF000000,
        );
        expect(incomeId, greaterThan(0));
      },
    );

    test(
      'rename validates non-empty and prevents duplicate sibling names',
      () async {
        final id1 = await repo.create(
          name: 'Snacks',
          kind: 'expense',
          iconName: 'label',
          colorValue: 0xFF000000,
        );
        final id2 = await repo.create(
          name: 'Drinks',
          kind: 'expense',
          iconName: 'label',
          colorValue: 0xFF000000,
        );

        expect(() => repo.rename(id1, '  '), throwsArgumentError);
        expect(() => repo.rename(id1, 'drinks'), throwsArgumentError);

        await repo.rename(id2, 'Beverages');
        final updated = await repo.getById(id2);
        expect(updated?.name, 'Beverages');
      },
    );
  });

  group('CategoriesScreen widget tests', () {
    Widget buildScreen() {
      return ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const CategoriesScreen(),
        ),
      );
    }

    testWidgets('shows inline validation on empty and duplicate category add', (
      tester,
    ) async {
      await tester.pumpWidget(buildScreen());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add Category'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a category name.'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Food & Dining');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
        find.text('A category named "Food & Dining" already exists'),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextField), 'Subscriptions');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Subscriptions'), 200.0);
      expect(find.text('Subscriptions'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    testWidgets('can archive with confirmation and restore via Show archived', (
      tester,
    ) async {
      await repo.create(
        name: 'TempCat',
        kind: 'expense',
        iconName: 'label',
        colorValue: 0xFF000000,
      );

      await tester.pumpWidget(buildScreen());
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('TempCat'), 200.0);
      final tile = find.ancestor(
        of: find.text('TempCat'),
        matching: find.byType(ListTile),
      );
      await tester.tap(
        find.descendant(
          of: tile,
          matching: find.byType(PopupMenuButton<String>),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Archive'));
      await tester.pumpAndSettle();

      expect(find.text('Archive category'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Archive'));
      await tester.pumpAndSettle();

      expect(find.text('TempCat'), findsNothing);

      await tester.tap(find.text('Show archived'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('TempCat'), 200.0);
      expect(find.text('TempCat'), findsOneWidget);
      expect(find.text('Archived'), findsOneWidget);

      final archivedTile = find.ancestor(
        of: find.text('TempCat'),
        matching: find.byType(ListTile),
      );
      await tester.tap(
        find.descendant(
          of: archivedTile,
          matching: find.byType(PopupMenuButton<String>),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Restore'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Show archived'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('TempCat'), 200.0);
      expect(find.text('TempCat'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
  });
}
