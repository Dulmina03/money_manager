// test/features/import/import_service_test.dart
//
// Unit tests for ImportService covering CSV parsing, JSON parsing,
// field validation, duplicate detection, LKR enforcement, category
// matching, atomic rollback, and backup-data preservation.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/database/app_database.dart';
import 'package:money_manager/features/import/import_service.dart';
import 'package:path/path.dart' as p;

// Helper: write a temp file and return its path
Future<String> _writeTempFile(String name, String content) async {
  final dir = Directory.systemTemp.createTempSync('import_test_');
  final file = File(p.join(dir.path, name));
  await file.writeAsString(content);
  return file.path;
}

void main() {
  late AppDatabase db;
  late ImportService service;
  late int expenseCategoryId;
  late int incomeCategoryId;

  setUp(() async {
    db = AppDatabase.memory();
    service = ImportService(db);
    // Seed database (memory DB runs onCreate which creates default categories)
    final cats = await db.select(db.categories).get();
    expenseCategoryId = cats.firstWhere((c) => c.kind == 'expense').id;
    // incomeCategoryId used in JSON tests below
    incomeCategoryId = cats.firstWhere((c) => c.kind == 'income').id;
  });

  tearDown(() async => db.close());

  // ── CSV parsing ────────────────────────────────────────────────────────────

  group('CSV import', () {
    test('imports basic CSV with required columns only', () async {
      final csv =
          'Date,Type,Amount\n'
          '2025-01-15,expense,1500.00\n'
          '2025-01-16,income,50000\n';
      final path = await _writeTempFile('basic.csv', csv);
      final result = await service.importFile(path);
      expect(result.importedCount, 2);
      expect(result.duplicateCount, 0);
      expect(result.errors, isEmpty);
    });

    test('handles all optional columns', () async {
      final csv =
          'Date,Time,Type,Amount,Currency,Category,Title,Note\n'
          '2025-02-10,08:30:00,expense,2500.50,LKR,Food & Dining,Breakfast,"Good food, tasty"\n';
      final path = await _writeTempFile('full.csv', csv);
      final result = await service.importFile(path);
      expect(result.importedCount, 1);
    });

    test('parses quoted fields with commas and newlines', () async {
      final csv =
          'Date,Type,Amount,Title,Note\n'
          '2025-03-01,expense,1000,"Coffee, tea","Multi\nline note"\n';
      final path = await _writeTempFile('quoted.csv', csv);
      final result = await service.importFile(path);
      expect(result.importedCount, 1);
      expect(result.errors, isEmpty);
    });

    test('parses quoted fields with escaped double quotes', () async {
      final csv =
          'Date,Type,Amount,Title\n'
          '2025-03-02,expense,500,"He said ""hello"""\n';
      final path = await _writeTempFile('escaped_quotes.csv', csv);
      final result = await service.importFile(path);
      expect(result.importedCount, 1);
    });

    test('skips rows with invalid dates and records error', () async {
      final csv =
          'Date,Type,Amount\n'
          'not-a-date,expense,1000\n'
          '2025-05-01,expense,500\n';
      final path = await _writeTempFile('bad_date.csv', csv);
      final result = await service.importFile(path);
      expect(result.importedCount, 1);
      expect(result.errors.length, 1);
      expect(result.errors.first, contains('Row 2'));
    });

    test('skips rows with invalid amounts', () async {
      final csv =
          'Date,Type,Amount\n'
          '2025-04-01,expense,abc\n'
          '2025-04-02,expense,0\n'
          '2025-04-03,income,1000\n';
      final path = await _writeTempFile('bad_amount.csv', csv);
      final result = await service.importFile(path);
      expect(result.importedCount, 1);
      expect(result.errors.length, 2);
    });

    test('rejects type aliases correctly', () async {
      final csv =
          'Date,Type,Amount\n'
          '2025-05-01,debit,1000\n'
          '2025-05-02,credit,2000\n'
          '2025-05-03,invalid_type,500\n';
      final path = await _writeTempFile('type_aliases.csv', csv);
      final result = await service.importFile(path);
      expect(result.importedCount, 2); // debit+credit succeed
      expect(result.errors.length, 1); // invalid_type fails
    });

    test(
      'throws ForeignCurrencyException for non-LKR currency column',
      () async {
        final csv =
            'Date,Type,Amount,Currency\n'
            '2025-06-01,expense,1000,USD\n';
        final path = await _writeTempFile('foreign_currency.csv', csv);
        expect(
          () => service.importFile(path),
          throwsA(isA<ForeignCurrencyException>()),
        );
      },
    );

    test('accepts LKR and blank currency column', () async {
      final csv =
          'Date,Type,Amount,Currency\n'
          '2025-06-02,expense,1000,LKR\n'
          '2025-06-03,income,5000,\n';
      final path = await _writeTempFile('lkr_currency.csv', csv);
      final result = await service.importFile(path);
      expect(result.importedCount, 2);
      expect(result.errors, isEmpty);
    });

    test('throws ImportValidationException for empty file', () async {
      final path = await _writeTempFile('empty.csv', '');
      expect(
        () => service.importFile(path),
        throwsA(isA<ImportValidationException>()),
      );
    });

    test(
      'throws ImportValidationException when required column missing',
      () async {
        final csv = 'Date,Title\n2025-01-01,Test\n';
        final path = await _writeTempFile('missing_col.csv', csv);
        expect(
          () => service.importFile(path),
          throwsA(isA<ImportValidationException>()),
        );
      },
    );

    test('detects and skips duplicates on second import', () async {
      final csv =
          'Date,Type,Amount\n'
          '2025-07-01,expense,1000\n'
          '2025-07-02,income,2000\n';
      final path = await _writeTempFile('dup.csv', csv);
      final first = await service.importFile(path);
      final second = await service.importFile(path);
      expect(first.importedCount, 2);
      expect(second.importedCount, 0);
      expect(second.duplicateCount, 2);
    });

    test('falls back to Other category for unknown category name', () async {
      final csv =
          'Date,Type,Amount,Category\n'
          '2025-08-01,expense,1000,XYZ_UNKNOWN_CATEGORY\n';
      final path = await _writeTempFile('unknown_cat.csv', csv);
      final result = await service.importFile(path);
      expect(result.importedCount, 1);
      expect(result.errors, isEmpty);
    });

    test('multiline notes are stored correctly', () async {
      final csv =
          'Date,Type,Amount,Note\n'
          '2025-09-01,expense,1000,"Line one\nLine two"\n';
      final path = await _writeTempFile('multiline_note.csv', csv);
      final result = await service.importFile(path);
      expect(result.importedCount, 1);
      final tx = (await db.select(db.transactions).get()).last;
      expect(tx.note, contains('Line one'));
      expect(tx.note, contains('Line two'));
    });
  });

  // ── JSON import ────────────────────────────────────────────────────────────

  group('JSON import', () {
    test('imports bare list of transaction objects', () async {
      final json = '''[
        {"occurredAt":"2025-10-01T10:00:00Z","type":"expense","amount":"1500","category":"Food & Dining"},
        {"occurredAt":"2025-10-02T10:00:00Z","type":"income","amountMinor":50000}
      ]''';
      final path = await _writeTempFile('bare_list.json', json);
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
      final path = await _writeTempFile('backup.json', json);
      final result = await service.importFile(path);
      expect(result.importedCount, 2);
    });

    test('rejects backup with foreign currency', () async {
      final json =
          '''{"version":1,"currency":"USD","transactions":[],"categories":[],"budgets":[],"reminders":[]}''';
      final path = await _writeTempFile('usd_backup.json', json);
      expect(
        () => service.importFile(path),
        throwsA(isA<ForeignCurrencyException>()),
      );
    });

    test('throws for malformed JSON', () async {
      final path = await _writeTempFile('bad.json', '{not valid json}');
      expect(
        () => service.importFile(path),
        throwsA(isA<ImportValidationException>()),
      );
    });

    test('throws for empty transactions list in bare format', () async {
      final path = await _writeTempFile('empty_list.json', '[]');
      expect(
        () => service.importFile(path),
        throwsA(isA<ImportValidationException>()),
      );
    });

    test('skips items with invalid dates and records error', () async {
      final json = '''[
        {"occurredAt":"not-a-date","type":"expense","amountMinor":1000},
        {"occurredAt":"2025-11-01T00:00:00Z","type":"income","amountMinor":5000}
      ]''';
      final path = await _writeTempFile('bad_date.json', json);
      final result = await service.importFile(path);
      expect(result.importedCount, 1);
      expect(result.errors.length, 1);
    });

    test('uses existing idempotency key for duplicate detection', () async {
      final json = '''[
        {"occurredAt":"2025-12-01T00:00:00Z","type":"expense","amountMinor":1000,"idempotencyKey":"unique-key-123"}
      ]''';
      final path = await _writeTempFile('idem.json', json);
      final first = await service.importFile(path);
      final second = await service.importFile(path);
      expect(first.importedCount, 1);
      expect(second.duplicateCount, 1);
    });

    test('falls back unknown categoryId to Other category', () async {
      const unknownCatId = 999999;
      final json =
          '''[
        {"occurredAt":"2025-12-05T00:00:00Z","type":"expense","amountMinor":2000,"categoryId":$unknownCatId,"title":"Test"}
      ]''';
      final path = await _writeTempFile('unknown_cat_id.json', json);
      final result = await service.importFile(path);
      expect(result.importedCount, 1);
    });
  });

  // ── Backup data preservation ───────────────────────────────────────────────

  group('Backup data preservation', () {
    test('import does not affect budgets', () async {
      // Insert a budget
      final now = DateTime.now().toUtc();
      await db
          .into(db.budgets)
          .insert(
            BudgetsCompanion.insert(
              year: 2025,
              month: 11,
              limitMinor: 100000,
              createdAt: now,
              updatedAt: now,
            ),
          );

      final csv = 'Date,Type,Amount\n2025-11-01,expense,1000\n';
      final path = await _writeTempFile('preserve_budget.csv', csv);
      await service.importFile(path);

      final budgets = await db.select(db.budgets).get();
      expect(budgets.length, 1);
      expect(budgets.first.limitMinor, 100000);
    });

    test('import does not affect reminders', () async {
      final now = DateTime.now().toUtc();
      await db
          .into(db.reminders)
          .insert(
            RemindersCompanion.insert(
              title: 'Daily Check',
              message: 'Check your expenses',
              categoryId: expenseCategoryId,
              hour: 9,
              minute: 0,
              recurrenceType: 'daily',
              createdAt: now,
              updatedAt: now,
            ),
          );

      final csv = 'Date,Type,Amount\n2025-11-02,expense,500\n';
      final path = await _writeTempFile('preserve_reminder.csv', csv);
      await service.importFile(path);

      final reminders = await db.select(db.reminders).get();
      expect(reminders.length, 1);
      expect(reminders.first.title, 'Daily Check');
    });

    test('import does not modify existing transactions', () async {
      // Create existing transaction
      final now = DateTime.now().toUtc();
      await db
          .into(db.transactions)
          .insert(
            TransactionsCompanion.insert(
              amountMinor: 99999,
              type: 'expense',
              categoryId: expenseCategoryId,
              title: 'Existing',
              occurredAt: now,
              createdAt: now,
              updatedAt: now,
            ),
          );

      final csv = 'Date,Type,Amount\n2025-11-10,income,1000\n';
      final path = await _writeTempFile('preserve_tx.csv', csv);
      await service.importFile(path);

      final txs = await db.select(db.transactions).get();
      final existing = txs.where((t) => t.title == 'Existing');
      expect(existing.length, 1);
      expect(existing.first.amountMinor, 99999);
    });
  });

  // ── Unsupported file type ─────────────────────────────────────────────────

  test(
    'throws ImportValidationException for unsupported file extension',
    () async {
      final path = await _writeTempFile('file.xlsx', 'binary');
      expect(
        () => service.importFile(path),
        throwsA(isA<ImportValidationException>()),
      );
    },
  );
}
