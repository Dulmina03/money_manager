import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/constants/app_constants.dart';
import 'package:money_manager/core/database/app_database.dart';
import 'package:money_manager/features/settings/data/csv_export_service.dart';
import 'package:money_manager/features/settings/data/json_backup_service.dart';

void main() {
  group('CsvExportService Tests', () {
    const service = CsvExportService();

    test('escapes special characters correctly according to RFC 4180', () {
      expect(CsvExportService.escapeCsvField('normal text'), 'normal text');
      expect(CsvExportService.escapeCsvField('hello, world'), '"hello, world"');
      expect(
        CsvExportService.escapeCsvField('hello "world"'),
        '"hello ""world"""',
      );
      expect(
        CsvExportService.escapeCsvField('line 1\nline 2'),
        '"line 1\nline 2"',
      );
    });

    test('generates valid CSV with header for empty transaction list', () {
      final csv = service.generateCsv(transactions: [], categoriesById: {});

      final lines = csv.trim().split('\n');
      expect(lines.length, 1);
      expect(
        lines.first,
        'Transaction ID,Date,Time,Type,Amount,Currency,Category,Title,Note,Source',
      );
    });

    test('exports transactions with LKR currency and accurate values', () {
      final tx = Transaction(
        id: 101,
        amountMinor: 25050, // 250.50 LKR
        type: 'expense',
        categoryId: 1,
        title: 'Breakfast, Tea & Bun',
        note: 'Tasty "morning" snack',
        occurredAt: DateTime.utc(2026, 11, 20, 8, 30, 0),
        createdAt: DateTime.utc(2026, 11, 20, 8, 30, 0),
        updatedAt: DateTime.utc(2026, 11, 20, 8, 30, 0),
        source: 'manual',
      );

      final category = Category(
        id: 1,
        name: 'Food & Dining',
        kind: 'expense',
        iconName: 'restaurant',
        colorValue: 0xFF7845EC,
        sortOrder: 0,
        isArchived: false,
        isDefault: true,
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      );

      final csv = service.generateCsv(
        transactions: [tx],
        categoriesById: {1: category},
      );

      final lines = csv.trim().split('\n');
      expect(lines.length, 2);
      expect(lines[1], contains('101'));
      expect(lines[1], contains('250.50'));
      expect(lines[1], contains('LKR'));
      expect(lines[1], contains('Food & Dining'));
      expect(lines[1], contains('"Breakfast, Tea & Bun"'));
      expect(lines[1], contains('"Tasty ""morning"" snack"'));
    });

    test('neutralizes spreadsheet formula injection prefixes', () {
      expect(CsvExportService.escapeCsvField('=CMD()'), "'=CMD()");
      expect(CsvExportService.escapeCsvField('+1+1'), "'+1+1");
      expect(CsvExportService.escapeCsvField('-100'), "'-100");
      expect(CsvExportService.escapeCsvField('@SUM(A1)'), "'@SUM(A1)");
      expect(CsvExportService.escapeCsvField('=1,2'), '"\'=1,2"');
    });
  });

  group('JsonBackupService Tests', () {
    late AppDatabase db;
    late JsonBackupService service;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      service = JsonBackupService(db);
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'creates backup json with version, LKR currency, and database tables',
      () async {
        // Database has seeded default categories upon open
        final jsonStr = await service.createBackupJson();
        final validated = service.validateBackupJson(jsonStr);

        expect(validated['version'], 1);
        expect(validated['currency'], AppConstants.defaultCurrencyCode);
        expect(validated['appName'], AppConstants.appName);
        expect(validated['categories'], isA<List>());
        expect((validated['categories'] as List).isNotEmpty, isTrue);
      },
    );

    test('validates and rejects invalid or corrupted JSON files', () {
      expect(
        () => service.validateBackupJson('not valid json {[[['),
        throwsA(isA<BackupValidationException>()),
      );

      expect(
        () => service.validateBackupJson('{"version": 999}'),
        throwsA(isA<BackupValidationException>()),
      );

      expect(
        () => service.validateBackupJson('{"version": 1, "currency": "USD"}'),
        throwsA(isA<BackupValidationException>()),
      );

      expect(
        () => service.validateBackupJson('{"version": 1, "currency": "LKR"}'),
        throwsA(isA<BackupValidationException>()),
      );
    });

    test(
      'round-trip restore in replace mode wipes and restores cleanly',
      () async {
        // 1. Add custom category and transaction
        final catId = await db
            .into(db.categories)
            .insert(
              CategoriesCompanion.insert(
                name: 'Freelance Design',
                kind: 'income',
                iconName: 'work',
                colorValue: 0xFF40DFB4,
                createdAt: DateTime.utc(2026, 1, 1),
                updatedAt: DateTime.utc(2026, 1, 1),
              ),
            );

        await db
            .into(db.transactions)
            .insert(
              TransactionsCompanion.insert(
                amountMinor: 5000000, // 50,000 LKR
                type: 'income',
                categoryId: catId,
                title: 'Mobile App Project',
                occurredAt: DateTime.utc(2026, 11, 15, 10, 0),
                createdAt: DateTime.utc(2026, 11, 15, 10, 0),
                updatedAt: DateTime.utc(2026, 11, 15, 10, 0),
                idempotencyKey: const Value('tx-unique-123'),
              ),
            );

        // 2. Create backup
        final backupJson = await service.createBackupJson();

        // 3. Mutate database (add dummy data)
        await db
            .into(db.transactions)
            .insert(
              TransactionsCompanion.insert(
                amountMinor: 1000,
                type: 'expense',
                categoryId: catId,
                title: 'Temporary item',
                occurredAt: DateTime.utc(2026, 11, 20),
                createdAt: DateTime.utc(2026, 11, 20),
                updatedAt: DateTime.utc(2026, 11, 20),
              ),
            );

        var txList = await db.select(db.transactions).get();
        expect(txList.length, 2);

        // 4. Restore with replace mode
        final result = await service.restoreBackup(
          backupJson,
          mode: RestoreMode.replace,
        );

        expect(result.transactionsRestored, 1);
        txList = await db.select(db.transactions).get();
        expect(txList.length, 1);
        expect(txList.first.title, 'Mobile App Project');
        expect(txList.first.amountMinor, 5000000);
        expect(txList.first.idempotencyKey, 'tx-unique-123');
      },
    );

    test('round-trip restore in merge mode preserves existing and avoids duplicates', () async {
      final catId = await db
          .into(db.categories)
          .insert(
            CategoriesCompanion.insert(
              name: 'Groceries Plus',
              kind: 'expense',
              iconName: 'shopping_cart',
              colorValue: 0xFF7845EC,
              createdAt: DateTime.utc(2026, 1, 1),
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
          );

      await db
          .into(db.transactions)
          .insert(
            TransactionsCompanion.insert(
              amountMinor: 150000, // 1,500 LKR
              type: 'expense',
              categoryId: catId,
              title: 'Supermarket vegetables',
              occurredAt: DateTime.utc(2026, 11, 10),
              createdAt: DateTime.utc(2026, 11, 10),
              updatedAt: DateTime.utc(2026, 11, 10),
              idempotencyKey: const Value('tx-veg-001'),
            ),
          );

      final backupJson = await service.createBackupJson();

      // In merge mode, restore the same backup: should skip duplicates
      final result = await service.restoreBackup(
        backupJson,
        mode: RestoreMode.merge,
      );

      expect(result.categoriesRestored, 0); // already exists
      expect(result.transactionsRestored, 0); // duplicate key skipped

      final txList = await db.select(db.transactions).get();
      expect(txList.length, 1);
    });

    test(
      'restore operation is atomic and protects existing data on failure',
      () async {
        final countBefore = (await db.select(db.categories).get()).length;

        // Malformed date or invalid type inside categories array
        const corruptBackup = '''
      {
        "version": 1,
        "currency": "LKR",
        "categories": [
          {
            "id": 999,
            "name": "Broken Category",
            "kind": "expense",
            "createdAt": "NOT_A_VALID_DATE",
            "updatedAt": "NOT_A_VALID_DATE"
          }
        ],
        "transactions": [],
        "budgets": [],
        "reminders": []
      }
      ''';

        expect(
          () => service.restoreBackup(corruptBackup, mode: RestoreMode.replace),
          throwsA(anything),
        );

        // Verify that database was rolled back and previous categories remain intact
        final countAfter = (await db.select(db.categories).get()).length;
        expect(countAfter, countBefore);
      },
    );
  });
}
