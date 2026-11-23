import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/constants/app_constants.dart';
import 'package:money_manager/core/database/app_database.dart';
import 'package:money_manager/features/settings/data/json_backup_service.dart';

void main() {
  group('Milestone 23: Comprehensive JSON Backup & Restore Verification', () {
    late AppDatabase db;
    late JsonBackupService service;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      service = JsonBackupService(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('preserves full relational graph: categories, txns, budgets, reminders, settings', () async {
      // 1. Insert custom category with emoji and colors
      final catId = await db
          .into(db.categories)
          .insert(
            CategoriesCompanion.insert(
              name: '🍜 Ramen & Dining',
              kind: 'expense',
              iconName: 'restaurant',
              colorValue: 0xFF7845EC,
              sortOrder: const Value(5),
              createdAt: DateTime.utc(2026, 1, 15, 12, 0),
              updatedAt: DateTime.utc(2026, 1, 15, 12, 0),
            ),
          );

      // 2. Insert transaction with full details
      await db
          .into(db.transactions)
          .insert(
            TransactionsCompanion.insert(
              amountMinor: 245000, // 2,450.00 LKR
              type: 'expense',
              categoryId: catId,
              title: 'Japanese Dinner',
              note: const Value('Dinner with team, paid via card'),
              occurredAt: DateTime.utc(2026, 11, 22, 19, 30),
              createdAt: DateTime.utc(2026, 11, 22, 19, 30),
              updatedAt: DateTime.utc(2026, 11, 22, 19, 30),
              source: const Value('manual'),
              idempotencyKey: const Value('tx-ramen-999'),
            ),
          );

      // 3. Insert category budget
      await db
          .into(db.budgets)
          .insert(
            BudgetsCompanion.insert(
              year: 2026,
              month: 11,
              categoryId: Value(catId),
              limitMinor: 5000000, // 50,000 LKR
              createdAt: DateTime.utc(2026, 11, 1),
              updatedAt: DateTime.utc(2026, 11, 1),
            ),
          );

      // 4. Insert monthly overall budget
      await db
          .into(db.budgets)
          .insert(
            BudgetsCompanion.insert(
              year: 2026,
              month: 11,
              categoryId: const Value(null),
              limitMinor: 10000000, // 100,000 LKR
              createdAt: DateTime.utc(2026, 11, 1),
              updatedAt: DateTime.utc(2026, 11, 1),
            ),
          );

      // 5. Insert reminder with recurrence
      await db
          .into(db.reminders)
          .insert(
            RemindersCompanion.insert(
              title: 'Dinner Log Reminder',
              message: 'Remember to log evening meals',
              categoryId: catId,
              hour: 20,
              minute: 30,
              recurrenceType: 'daily',
              recurrenceJson: const Value('{"type":"daily"}'),
              isEnabled: const Value(true),
              createdAt: DateTime.utc(2026, 11, 1),
              updatedAt: DateTime.utc(2026, 11, 1),
            ),
          );

      // 6. Insert custom app setting
      await db
          .into(db.appSettings)
          .insert(
            AppSettingsCompanion.insert(
              key: 'user_preferred_theme',
              value: 'purple_mint',
            ),
          );

      // 7. Generate Backup JSON
      final jsonString = await service.createBackupJson();
      final validated = service.validateBackupJson(jsonString);

      expect(validated['version'], 1);
      expect(validated['currency'], AppConstants.defaultCurrencyCode);
      expect(validated['appName'], AppConstants.appName);

      // Verify that category emoji was preserved in JSON
      final cats = (validated['categories'] as List)
          .cast<Map<String, dynamic>>();
      final customCat = cats.firstWhere(
        (c) => c['name'] == '🍜 Ramen & Dining',
      );
      expect(customCat['colorValue'], 0xFF7845EC);

      // 8. Test Replace Mode on a fresh clean database
      final freshDb = AppDatabase(NativeDatabase.memory());
      final freshBackupService = JsonBackupService(freshDb);

      final result = await freshBackupService.restoreBackup(
        jsonString,
        mode: RestoreMode.replace,
      );

      expect(result.categoriesRestored, cats.length);
      expect(result.transactionsRestored, 1);
      expect(result.budgetsRestored, 2);
      expect(result.remindersRestored, 1);
      expect(
        result.settingsRestored,
        2,
      ); // currency_code + user_preferred_theme

      final restoredTx = await freshDb.select(freshDb.transactions).get();
      expect(restoredTx.length, 1);
      expect(restoredTx.first.title, 'Japanese Dinner');
      expect(restoredTx.first.amountMinor, 245000);
      expect(restoredTx.first.note, 'Dinner with team, paid via card');
      expect(restoredTx.first.idempotencyKey, 'tx-ramen-999');

      // Check category foreign key mapping
      final restoredCat = await (freshDb.select(
        freshDb.categories,
      )..where((c) => c.name.equals('🍜 Ramen & Dining'))).getSingle();
      expect(restoredTx.first.categoryId, restoredCat.id);

      // Check budgets
      final restoredBudgets = await freshDb.select(freshDb.budgets).get();
      expect(restoredBudgets.length, 2);
      final catBudget = restoredBudgets.firstWhere((b) => b.categoryId != null);
      expect(catBudget.categoryId, restoredCat.id);
      expect(catBudget.limitMinor, 5000000);

      // Check reminders
      final restoredReminders = await freshDb.select(freshDb.reminders).get();
      expect(restoredReminders.length, 1);
      expect(restoredReminders.first.categoryId, restoredCat.id);
      expect(restoredReminders.first.title, 'Dinner Log Reminder');

      // Check settings
      final restoredSettings = await freshDb.select(freshDb.appSettings).get();
      expect(
        restoredSettings.firstWhere((s) => s.key == 'currency_code').value,
        'LKR',
      );
      expect(
        restoredSettings
            .firstWhere((s) => s.key == 'user_preferred_theme')
            .value,
        'purple_mint',
      );

      await freshDb.close();
    });

    test('currency protection: foreign currency in backup is rejected during validation', () {
      const foreignBackup = '''
      {
        "version": 1,
        "currency": "USD",
        "appName": "Money Manager",
        "categories": [],
        "transactions": [],
        "budgets": [],
        "reminders": []
      }
      ''';

      expect(
        () => service.restoreBackup(foreignBackup, mode: RestoreMode.merge),
        throwsA(
          isA<BackupValidationException>().having(
            (e) => e.message,
            'message',
            contains('Incompatible currency: USD'),
          ),
        ),
      );
    });

    test(
      'currency protection: settings key cannot overwrite permanent LKR',
      () async {
        const tamperBackup = '''
      {
        "version": 1,
        "currency": "LKR",
        "appName": "Money Manager",
        "categories": [],
        "transactions": [],
        "budgets": [],
        "reminders": [],
        "settings": [
          {"key": "currency_code", "value": "EUR"}
        ]
      }
      ''';

        await service.restoreBackup(tamperBackup, mode: RestoreMode.merge);

        final settings = await db.select(db.appSettings).get();
        final curr = settings.firstWhere((s) => s.key == 'currency_code');
        expect(curr.value, 'LKR'); // Protected from being overwritten
      },
    );
  });
}
