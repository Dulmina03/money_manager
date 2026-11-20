// test/features/import/import_service_test.dart

import 'dart:io';

import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/database/app_database.dart';
import 'package:money_manager/features/categories/data/category_repository.dart';
import 'package:money_manager/features/import/import_service.dart';
import 'package:path/path.dart' as p;

Future<String> _writeTempFile(String name, List<int> bytes) async {
  final dir = Directory.systemTemp.createTempSync('import_test_');
  final file = File(p.join(dir.path, name));
  await file.writeAsBytes(bytes);
  return file.path;
}

Future<String> _writeTempStringFile(String name, String content) async {
  final dir = Directory.systemTemp.createTempSync('import_test_');
  final file = File(p.join(dir.path, name));
  await file.writeAsString(content);
  return file.path;
}

void main() {
  late AppDatabase db;
  late CategoryRepository categoryRepo;
  late ImportService service;
  late int expenseCategoryId;
  late int incomeCategoryId;

  setUp(() async {
    db = AppDatabase.memory();
    categoryRepo = CategoryRepository(db);
    service = ImportService(db, categoryRepo);
    final cats = await db.select(db.categories).get();
    expenseCategoryId = cats.firstWhere((c) => c.kind == 'expense').id;
    incomeCategoryId = cats.firstWhere((c) => c.kind == 'income').id;
  });

  tearDown(() async => db.close());

  // ── 1. Actual Excel File Verification ─────────────────────────────────────

  group('Actual Excel Export Verification (01-01-2026_31-12-2026.xlsx)', () {
    const filePath = 'test/fixtures/actual_export.xlsx';

    test('preview matches exact user expected figures', () async {
      final file = File(filePath);
      expect(file.existsSync(), isTrue);

      final preview = await service.previewFile(filePath);

      // Verify user requirement figures:
      // - Total rows: 461
      // - Expense transactions: 461
      // - Income transactions: 0
      // - Total expenses: LKR 174,589
      // - Food: 439 transactions, LKR 158,434
      // - Transport: 13 transactions, LKR 8,240
      // - Social Life: 9 transactions, LKR 7,915
      // - Date range: 5 January 2026 to 10 November 2026
      expect(preview.totalRows, 461);
      expect(preview.expenseCount, 461);
      expect(preview.incomeCount, 0);
      expect(preview.totalExpenseAmount.minorUnits, 17458900); // 174,589.00
      expect(preview.totalIncomeAmount.minorUnits, 0);

      final food = preview.categorySummaries.firstWhere(
        (c) => c.name.contains('Food'),
      );
      expect(food.count, 439);
      expect(food.totalAmount.minorUnits, 15843400);

      final transport = preview.categorySummaries.firstWhere(
        (c) => c.name.contains('Transport'),
      );
      expect(transport.count, 13);
      expect(transport.totalAmount.minorUnits, 824000);

      final social = preview.categorySummaries.firstWhere(
        (c) => c.name.contains('Social Life'),
      );
      expect(social.count, 9);
      expect(social.totalAmount.minorUnits, 791500);

      expect(preview.earliestDate?.year, 2026);
      expect(preview.earliestDate?.month, 1);
      expect(preview.earliestDate?.day, 5);

      expect(preview.latestDate?.year, 2026);
      expect(preview.latestDate?.month, 11);
      expect(preview.latestDate?.day, 10);
    });

    test(
      'import commits all 461 rows and creates required categories with emoji',
      () async {
        final result = await service.importFile(filePath);

        expect(result.importedCount, 461);
        expect(result.duplicateCount, 0);
        expect(result.errors, isEmpty);

        // Verify in SQLite database
        final txs = await db.select(db.transactions).get();
        expect(txs.length, 461);

        // Verify category creation with emoji
        final cats = await db.select(db.categories).get();
        expect(cats.any((c) => c.name == '🍜 Food'), isTrue);
        expect(cats.any((c) => c.name == '🚖 Transport'), isTrue);
        expect(cats.any((c) => c.name == '👬🏻 Social Life'), isTrue);

        // Verify note from row 26 ('Home') is preserved
        final transportTxs = txs.where((t) => t.amountMinor == 64000).toList();
        expect(
          transportTxs.any((t) => t.note != null && t.note!.contains('Home')),
          isTrue,
        );
      },
    );

    test(
      're-importing the same source file skips all rows as duplicates',
      () async {
        final first = await service.importFile(filePath);
        expect(first.importedCount, 461);

        final second = await service.importFile(filePath);
        expect(second.importedCount, 0);
        expect(second.duplicateCount, 461);

        // Database still has exactly 461 rows
        final txs = await db.select(db.transactions).get();
        expect(txs.length, 461);
      },
    );

    test(
      'preserves identical genuine duplicate rows present in original file',
      () async {
        // In this file, there are 2 identical pairs:
        // - 150.00 on 2026-01-29 00:36:13
        // - 290.00 on 2026-07-24 08:31:31
        await service.importFile(filePath);

        final txs = await db.select(db.transactions).get();
        final pair150 = txs.where((t) => t.amountMinor == 15000).toList();
        expect(pair150.length, greaterThanOrEqualTo(2));

        final pair290 = txs.where((t) => t.amountMinor == 29000).toList();
        expect(pair290.length, greaterThanOrEqualTo(2));
      },
    );
  });

  // ── 2. XLSX Unit Tests ────────────────────────────────────────────────────

  group('XLSX Import Logic & Error Handling', () {
    test(
      'handles duplicate Account column names and maps first as source account',
      () async {
        final excel = Excel.createExcel();
        final sheet = excel['Money Manager'];
        sheet.appendRow([
          TextCellValue('Date'),
          TextCellValue('Account'),
          TextCellValue('Category'),
          TextCellValue('Subcategory'),
          TextCellValue('Note'),
          TextCellValue('LKR'),
          TextCellValue('Income/Expense'),
          TextCellValue('Tag'),
          TextCellValue('Description'),
          TextCellValue('Amount'),
          TextCellValue('Currency'),
          TextCellValue('Account'), // second Account col
        ]);
        sheet.appendRow([
          DateTimeCellValue(
            year: 2026,
            month: 3,
            day: 15,
            hour: 10,
            minute: 30,
          ),
          TextCellValue('Savings'),
          TextCellValue('Food'),
          TextCellValue('Lunch'),
          TextCellValue('Office meal'),
          DoubleCellValue(500.0),
          TextCellValue('Expense'),
          TextCellValue(''),
          TextCellValue('Fried Rice'),
          DoubleCellValue(500.0),
          TextCellValue('LKR'),
          DoubleCellValue(500.0), // numeric value in second Account col
        ]);

        final bytes = excel.save()!;
        final path = await _writeTempFile('dup_account.xlsx', bytes);

        final result = await service.importFile(path);
        expect(result.importedCount, 1);

        final tx = (await db.select(db.transactions).get()).last;
        expect(tx.title, 'Fried Rice');
        expect(tx.note, contains('Office meal'));
        expect(tx.note, contains('Subcategory: Lunch'));
        expect(tx.note, contains('Account: Savings'));
        expect(tx.amountMinor, 50000);
      },
    );

    test('rejects file when LKR and Amount columns disagree', () async {
      final excel = Excel.createExcel();
      final sheet = excel['Money Manager'];
      sheet.appendRow([
        TextCellValue('Date'),
        TextCellValue('Category'),
        TextCellValue('LKR'),
        TextCellValue('Amount'),
        TextCellValue('Currency'),
      ]);
      sheet.appendRow([
        DateTimeCellValue(year: 2026, month: 3, day: 15, hour: 10, minute: 30),
        TextCellValue('Food'),
        DoubleCellValue(500.0),
        DoubleCellValue(750.0), // Mismatch!
        TextCellValue('LKR'),
      ]);

      final bytes = excel.save()!;
      final path = await _writeTempFile('mismatch.xlsx', bytes);

      final result = await service.importFile(path);
      expect(result.importedCount, 0);
      expect(result.errors.length, 1);
      expect(result.errors.first, contains('disagree'));
    });

    test('rejects file with non-LKR currency', () async {
      final excel = Excel.createExcel();
      final sheet = excel['Money Manager'];
      sheet.appendRow([
        TextCellValue('Date'),
        TextCellValue('Category'),
        TextCellValue('Amount'),
        TextCellValue('Currency'),
      ]);
      sheet.appendRow([
        DateTimeCellValue(year: 2026, month: 3, day: 15, hour: 10, minute: 30),
        TextCellValue('Food'),
        DoubleCellValue(500.0),
        TextCellValue('USD'),
      ]);

      final bytes = excel.save()!;
      final path = await _writeTempFile('usd.xlsx', bytes);

      expect(
        () => service.importFile(path),
        throwsA(isA<ForeignCurrencyException>()),
      );
    });

    test('rejects invalid or empty Excel file', () async {
      final path = await _writeTempStringFile(
        'corrupt.xlsx',
        'not an excel file',
      );
      expect(
        () => service.importFile(path),
        throwsA(isA<ImportValidationException>()),
      );
    });
  });

  // ── 3. CSV Import Tests ───────────────────────────────────────────────────

  group('CSV import', () {
    test('imports basic CSV with required columns only', () async {
      final csv =
          'Date,Type,Amount\n'
          '2025-01-15,expense,1500.00\n'
          '2025-01-16,income,50000\n';
      final path = await _writeTempStringFile('basic.csv', csv);
      final result = await service.importFile(path);
      expect(result.importedCount, 2);
      expect(result.duplicateCount, 0);
      expect(result.errors, isEmpty);
    });

    test('handles quoted fields with commas and newlines', () async {
      final csv =
          'Date,Type,Amount,Title,Note\n'
          '2025-03-01,expense,1000,"Coffee, tea","Multi\nline note"\n';
      final path = await _writeTempStringFile('quoted.csv', csv);
      final result = await service.importFile(path);
      expect(result.importedCount, 1);
      expect(result.errors, isEmpty);
    });

    test(
      'throws ForeignCurrencyException for non-LKR currency column in CSV',
      () async {
        final csv =
            'Date,Type,Amount,Currency\n'
            '2025-06-01,expense,1000,USD\n';
        final path = await _writeTempStringFile('foreign_currency.csv', csv);
        expect(
          () => service.importFile(path),
          throwsA(isA<ForeignCurrencyException>()),
        );
      },
    );
  });

  // ── 4. JSON Import Tests ──────────────────────────────────────────────────

  group('JSON import', () {
    test('imports bare list of transaction objects', () async {
      final json = '''[
        {"occurredAt":"2025-10-01T10:00:00Z","type":"expense","amount":"1500","category":"Food & Dining"},
        {"occurredAt":"2025-10-02T10:00:00Z","type":"income","amountMinor":50000}
      ]''';
      final path = await _writeTempStringFile('bare_list.json', json);
      final result = await service.importFile(path);
      expect(result.importedCount, 2);
    });

    test('imports full backup envelope with transactions key', () async {
      final json =
          '''
      {
        "version": 1,
        "currency": "LKR",
        "exportedAt": "2025-10-01T00:00:00Z",
        "transactions": [
          {"occurredAt":"2025-10-05T12:00:00Z","type":"expense","amountMinor":25000,"categoryId":$expenseCategoryId,"title":"Lunch"},
          {"occurredAt":"2025-10-06T12:00:00Z","type":"income","amountMinor":100000,"categoryId":$incomeCategoryId,"title":"Salary"}
        ],
        "categories": [], "budgets": [], "reminders": [], "settings": []
      }''';
      final path = await _writeTempStringFile('backup.json', json);
      final result = await service.importFile(path);
      expect(result.importedCount, 2);
    });
  });

  // ── 5. Data Preservation Tests ────────────────────────────────────────────

  group('Data preservation during import', () {
    test('import does not modify budgets or reminders', () async {
      final now = DateTime.now().toUtc();
      await db
          .into(db.budgets)
          .insert(
            BudgetsCompanion.insert(
              year: 2026,
              month: 1,
              limitMinor: 200000,
              createdAt: now,
              updatedAt: now,
            ),
          );

      await db
          .into(db.reminders)
          .insert(
            RemindersCompanion.insert(
              title: 'Daily Budget Check',
              message: 'Check your balance',
              categoryId: expenseCategoryId,
              hour: 20,
              minute: 0,
              recurrenceType: 'daily',
              createdAt: now,
              updatedAt: now,
            ),
          );

      const filePath = 'test/fixtures/actual_export.xlsx';
      await service.importFile(filePath);

      final budgets = await db.select(db.budgets).get();
      expect(budgets.length, 1);
      expect(budgets.first.limitMinor, 200000);

      final reminders = await db.select(db.reminders).get();
      expect(reminders.length, 1);
      expect(reminders.first.title, 'Daily Budget Check');
    });
  });
}
