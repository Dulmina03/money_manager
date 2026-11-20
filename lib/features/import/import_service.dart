// lib/features/import/import_service.dart
//
// Parses CSV and JSON transaction files and imports them atomically into the
// local database.  Only LKR transactions are accepted.  Duplicates (matched
// by idempotency key or exact field fingerprint) are skipped.
//
// Architecture: depends only on AppDatabase and CategoryRepository – it does
// NOT use TransactionRepository.create so that it can wrap many inserts in a
// single DB transaction without opening a nested transaction.

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/database/app_database.dart';
import '../../core/database/database_provider.dart';
import '../../core/utilities/money.dart';
import 'import_models.dart';

// ─── Provider ────────────────────────────────────────────────────────────────

final importServiceProvider = Provider<ImportService>((ref) {
  return ImportService(ref.watch(appDatabaseProvider));
});

// ─── Exceptions ──────────────────────────────────────────────────────────────

class ImportValidationException implements Exception {
  const ImportValidationException(this.message);
  final String message;
  @override
  String toString() => 'ImportValidationException: $message';
}

class ForeignCurrencyException implements Exception {
  const ForeignCurrencyException(this.currency);
  final String currency;
  @override
  String toString() =>
      'ForeignCurrencyException: file contains currency "$currency". '
      'Only LKR is supported.';
}

// ─── Service ─────────────────────────────────────────────────────────────────

/// Responsible for parsing, validating and atomically importing transaction
/// files (CSV or JSON) produced by this app or by an external spreadsheet.
class ImportService {
  ImportService(this._db);

  final AppDatabase _db;

  // ── Public entry point ────────────────────────────────────────────────────

  /// Detects the file type, parses it, validates all rows, and inserts them
  /// in a single DB transaction.
  ///
  /// Throws [ImportValidationException] for structural problems (bad format,
  /// empty file, missing required columns).
  /// Throws [ForeignCurrencyException] if the file explicitly declares a
  /// non-LKR currency.
  Future<ImportResult> importFile(String path) async {
    final ext = path.split('.').last.toLowerCase();
    if (ext == 'json') {
      return _importJson(path);
    } else if (ext == 'csv') {
      return _importCsv(path);
    } else {
      throw const ImportValidationException(
        'Unsupported file type. Choose a .csv or .json file.',
      );
    }
  }

  // ── CSV import ────────────────────────────────────────────────────────────

  Future<ImportResult> _importCsv(String path) async {
    final content = await File(path).readAsString();
    final rows = _parseCsv(content);

    if (rows.isEmpty) {
      throw const ImportValidationException('The CSV file is empty.');
    }

    final header = rows.first.map((h) => h.trim().toLowerCase()).toList();
    final dataRows = rows.skip(1).toList();

    if (dataRows.isEmpty) {
      throw const ImportValidationException(
        'The CSV file contains only a header row and no data.',
      );
    }

    // Map required columns
    final col = _mapCsvColumns(header);

    // Check for explicit non-LKR currency column
    _checkCsvCurrency(dataRows, header, col);

    // Load categories once
    final categories = await _allCategories();

    final errors = <String>[];
    final rows2import = <_ParsedRow>[];

    for (var i = 0; i < dataRows.length; i++) {
      final row = dataRows[i];
      final lineNo = i + 2; // 1-indexed, +1 for header
      try {
        final parsed = _parseCsvRow(row, col, categories, lineNo);
        rows2import.add(parsed);
      } catch (e) {
        errors.add(
          'Row $lineNo: ${e is ImportValidationException ? e.message : e.toString()}',
        );
      }
    }

    final result = await _insertRows(rows2import);
    return ImportResult(
      importedCount: result.importedCount,
      duplicateCount: result.duplicateCount,
      errors: [...result.errors, ...errors],
    );
  }

  // ── JSON import ───────────────────────────────────────────────────────────

  Future<ImportResult> _importJson(String path) async {
    final content = await File(path).readAsString();
    dynamic parsed;
    try {
      parsed = jsonDecode(content);
    } catch (_) {
      throw const ImportValidationException('The JSON file is not valid JSON.');
    }

    // Accept both a bare list and the full backup envelope
    List<dynamic> rawList;
    if (parsed is List) {
      rawList = parsed;
    } else if (parsed is Map<String, dynamic>) {
      // Full backup envelope: check currency
      final currency = parsed['currency'] as String?;
      if (currency != null && currency != AppConstants.defaultCurrencyCode) {
        throw ForeignCurrencyException(currency);
      }
      final txNode = parsed['transactions'];
      if (txNode is! List) {
        throw const ImportValidationException(
          'JSON backup has no "transactions" array.',
        );
      }
      rawList = txNode;
    } else {
      throw const ImportValidationException(
        'JSON file must be an array of transactions or a full backup object.',
      );
    }

    if (rawList.isEmpty) {
      throw const ImportValidationException(
        'The JSON file contains no transactions.',
      );
    }

    final categories = await _allCategories();
    final errors = <String>[];
    final rows2import = <_ParsedRow>[];

    for (var i = 0; i < rawList.length; i++) {
      final item = rawList[i];
      if (item is! Map<String, dynamic>) {
        errors.add('Item ${i + 1}: not a JSON object, skipped.');
        continue;
      }
      try {
        final parsed2 = _parseJsonItem(item, categories, i + 1);
        rows2import.add(parsed2);
      } catch (e) {
        errors.add(
          'Item ${i + 1}: ${e is ImportValidationException ? e.message : e.toString()}',
        );
      }
    }

    final result = await _insertRows(rows2import);
    return ImportResult(
      importedCount: result.importedCount,
      duplicateCount: result.duplicateCount,
      errors: [...result.errors, ...errors],
    );
  }

  // ── CSV parsing helpers ───────────────────────────────────────────────────

  /// RFC 4180 CSV parser that handles quoted fields (including embedded
  /// commas, double-quotes and newlines).
  List<List<String>> _parseCsv(String content) {
    final rows = <List<String>>[];
    final lines = <String>[];

    // Split on CRLF or LF while respecting quoted newlines
    final buffer = StringBuffer();
    bool inQuotes = false;
    for (var i = 0; i < content.length; i++) {
      final ch = content[i];
      if (ch == '"') {
        // Peek for escaped quote ""
        if (inQuotes && i + 1 < content.length && content[i + 1] == '"') {
          buffer.write('"');
          i++; // skip next
        } else {
          inQuotes = !inQuotes;
          buffer.write(ch);
        }
      } else if ((ch == '\r' || ch == '\n') && !inQuotes) {
        if (ch == '\r' && i + 1 < content.length && content[i + 1] == '\n') {
          i++; // skip LF of CRLF
        }
        lines.add(buffer.toString());
        buffer.clear();
      } else {
        buffer.write(ch);
      }
    }
    if (buffer.isNotEmpty) lines.add(buffer.toString());

    for (final line in lines) {
      if (line.trim().isEmpty) continue;
      rows.add(_splitCsvRow(line));
    }
    return rows;
  }

  List<String> _splitCsvRow(String line) {
    final fields = <String>[];
    var i = 0;
    while (i <= line.length) {
      if (i == line.length) {
        fields.add('');
        break;
      }
      if (line[i] == '"') {
        // Quoted field
        i++;
        final sb = StringBuffer();
        while (i < line.length) {
          if (line[i] == '"') {
            if (i + 1 < line.length && line[i + 1] == '"') {
              sb.write('"');
              i += 2;
            } else {
              i++; // closing quote
              break;
            }
          } else {
            sb.write(line[i]);
            i++;
          }
        }
        fields.add(sb.toString());
        // skip comma
        if (i < line.length && line[i] == ',') i++;
      } else {
        final start = i;
        while (i < line.length && line[i] != ',') {
          i++;
        }
        fields.add(line.substring(start, i));
        if (i < line.length) i++; // skip comma
      }
    }
    return fields;
  }

  /// Maps CSV header names to column indices.  Accepts the app's own export
  /// format and common spreadsheet variants.
  Map<String, int> _mapCsvColumns(List<String> header) {
    final aliases = <String, List<String>>{
      'date': ['date'],
      'time': ['time'],
      'type': ['type'],
      'amount': ['amount', 'amount_lkr', 'amount (lkr)'],
      'currency': ['currency'],
      'category': ['category'],
      'title': ['title', 'description', 'memo'],
      'note': ['note', 'notes', 'comment'],
    };

    final col = <String, int>{};
    for (final entry in aliases.entries) {
      for (final alias in entry.value) {
        final idx = header.indexOf(alias);
        if (idx >= 0) {
          col[entry.key] = idx;
          break;
        }
      }
    }

    // Required columns
    for (final req in ['date', 'type', 'amount']) {
      if (!col.containsKey(req)) {
        throw ImportValidationException(
          'CSV is missing required column "$req". '
          'Required columns: Date, Type, Amount.',
        );
      }
    }
    return col;
  }

  void _checkCsvCurrency(
    List<List<String>> dataRows,
    List<String> header,
    Map<String, int> col,
  ) {
    final currencyIdx = col['currency'];
    if (currencyIdx == null) return; // no currency column → assume LKR
    for (final row in dataRows) {
      if (currencyIdx >= row.length) continue;
      final c = row[currencyIdx].trim().toUpperCase();
      if (c.isNotEmpty && c != AppConstants.defaultCurrencyCode) {
        throw ForeignCurrencyException(c);
      }
    }
  }

  _ParsedRow _parseCsvRow(
    List<String> row,
    Map<String, int> col,
    List<Category> categories,
    int lineNo,
  ) {
    String field(String key) {
      final idx = col[key];
      if (idx == null || idx >= row.length) return '';
      return row[idx].trim();
    }

    final dateStr = field('date');
    final timeStr = field('time');
    final typeRaw = field('type').toLowerCase();
    final amountRaw = field('amount');
    final categoryRaw = field('category');
    final title = field('title');
    final note = field('note');

    final occurredAt = _parseDateTime(dateStr, timeStr, lineNo);
    final type = _parseType(typeRaw, lineNo);
    final amount = _parseAmount(amountRaw, lineNo);
    final categoryId = _resolveCategory(categoryRaw, type, categories, lineNo);

    // Build a deterministic idempotency key for duplicate detection
    final key = _buildKey(
      dateStr,
      timeStr,
      type,
      amountRaw,
      categoryRaw,
      title,
    );

    return _ParsedRow(
      amount: amount,
      type: type,
      categoryId: categoryId,
      title: title.isEmpty ? '—' : title,
      note: note.isEmpty ? null : note,
      occurredAt: occurredAt,
      idempotencyKey: key,
    );
  }

  // ── JSON row parsing ──────────────────────────────────────────────────────

  _ParsedRow _parseJsonItem(
    Map<String, dynamic> item,
    List<Category> categories,
    int itemNo,
  ) {
    // Support both backup format (amountMinor) and human-readable format (amount)
    int? amountMinor;
    if (item.containsKey('amountMinor')) {
      final v = item['amountMinor'];
      if (v is int) {
        amountMinor = v;
      } else {
        throw ImportValidationException('"amountMinor" must be an integer.');
      }
    } else {
      final v = item['amount']?.toString() ?? '';
      final money = Money.tryParse(v);
      if (money == null || money.minorUnits <= 0) {
        throw ImportValidationException('Invalid or missing "amount": "$v".');
      }
      amountMinor = money.minorUnits;
    }

    if (amountMinor <= 0) {
      throw const ImportValidationException(
        'Amount must be greater than zero.',
      );
    }

    final typeRaw = (item['type'] as String? ?? '').toLowerCase();
    final type = _parseType(typeRaw, itemNo);

    // Date
    final occurredAtRaw = item['occurredAt'] as String?;
    if (occurredAtRaw == null || occurredAtRaw.isEmpty) {
      throw const ImportValidationException('Missing "occurredAt" field.');
    }
    DateTime occurredAt;
    try {
      occurredAt = DateTime.parse(occurredAtRaw).toLocal();
    } catch (_) {
      throw ImportValidationException(
        'Invalid "occurredAt" date: "$occurredAtRaw". '
        'Use ISO 8601 format.',
      );
    }

    // Category by id or name
    int categoryId;
    if (item.containsKey('categoryId') && item['categoryId'] is int) {
      final id = item['categoryId'] as int;
      final cat = categories.where((c) => c.id == id).firstOrNull;
      if (cat == null) {
        // Fall back to 'Other' for the correct type
        categoryId = _fallbackCategory(type, categories, itemNo);
      } else {
        categoryId = cat.id;
      }
    } else {
      final catName = item['category'] as String? ?? '';
      categoryId = _resolveCategory(catName, type, categories, itemNo);
    }

    final title = (item['title'] as String? ?? '').trim();
    final note = item['note'] as String?;

    // Idempotency key – use original if present
    final origKey = item['idempotencyKey'] as String?;
    final key =
        origKey ??
        _buildKey(
          occurredAtRaw,
          '',
          type,
          amountMinor.toString(),
          categoryId.toString(),
          title,
        );

    return _ParsedRow(
      amount: Money.fromMinorUnits(amountMinor),
      type: type,
      categoryId: categoryId,
      title: title.isEmpty ? '—' : title,
      note: note?.trim().isEmpty == true ? null : note?.trim(),
      occurredAt: occurredAt,
      idempotencyKey: key,
    );
  }

  // ── Atomic DB insert ──────────────────────────────────────────────────────

  Future<ImportResult> _insertRows(List<_ParsedRow> rows) async {
    if (rows.isEmpty) {
      return const ImportResult(importedCount: 0, duplicateCount: 0);
    }

    // Load all existing idempotency keys for duplicate detection
    final existing = await _db.select(_db.transactions).get();
    final existingKeys = existing
        .map((t) => t.idempotencyKey)
        .whereType<String>()
        .toSet();

    var imported = 0;
    var duplicates = 0;
    final errors = <String>[];

    await _db.transaction(() async {
      for (final row in rows) {
        if (existingKeys.contains(row.idempotencyKey)) {
          duplicates++;
          continue;
        }
        final now = DateTime.now().toUtc();
        try {
          await _db
              .into(_db.transactions)
              .insert(
                TransactionsCompanion.insert(
                  amountMinor: row.amount.minorUnits,
                  type: row.type,
                  categoryId: row.categoryId,
                  title: row.title,
                  note: Value(row.note),
                  occurredAt: row.occurredAt.toUtc(),
                  createdAt: now,
                  updatedAt: now,
                  source: const Value('import'),
                  idempotencyKey: Value(row.idempotencyKey),
                ),
              );
          existingKeys.add(row.idempotencyKey);
          imported++;
        } catch (e) {
          errors.add('Failed to insert row (${row.idempotencyKey}): $e');
          rethrow; // triggers rollback of entire transaction
        }
      }
    });

    return ImportResult(
      importedCount: imported,
      duplicateCount: duplicates,
      errors: errors,
    );
  }

  // ── Shared validation helpers ─────────────────────────────────────────────

  DateTime _parseDateTime(String dateStr, String timeStr, int lineNo) {
    if (dateStr.isEmpty) {
      throw ImportValidationException('Date is required.');
    }
    // Try ISO 8601 first
    final iso = DateTime.tryParse(
      '${dateStr}T${timeStr.isEmpty ? '00:00:00' : timeStr}',
    );
    if (iso != null) return iso.toLocal();

    // Try d/M/yyyy and M/d/yyyy
    for (final fmt in [
      RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$'),
      RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$'),
    ]) {
      final m = fmt.firstMatch(dateStr);
      if (m != null) {
        try {
          final parts = [
            m.group(1)!,
            m.group(2)!,
            m.group(3)!,
          ].map(int.parse).toList();
          // Determine year/month/day based on pattern
          int year, month, day;
          if (dateStr.contains('-')) {
            year = parts[0];
            month = parts[1];
            day = parts[2];
          } else {
            day = parts[0];
            month = parts[1];
            year = parts[2];
          }
          return DateTime(year, month, day).toLocal();
        } catch (_) {
          // continue to next pattern
        }
      }
    }
    throw ImportValidationException(
      'Unrecognised date format "$dateStr". Use yyyy-MM-dd.',
    );
  }

  String _parseType(String raw, int lineNo) {
    if (raw == 'expense' || raw == 'income') return raw;
    // Aliases
    if (raw == 'debit' || raw == 'dr' || raw == 'exp') return 'expense';
    if (raw == 'credit' || raw == 'cr' || raw == 'inc') return 'income';
    throw ImportValidationException(
      'Invalid type "$raw". Must be "expense" or "income".',
    );
  }

  Money _parseAmount(String raw, int lineNo) {
    final cleaned = raw.replaceAll(RegExp(r'[^\d.]'), '');
    final money = Money.tryParse(cleaned);
    if (money == null || money.minorUnits <= 0) {
      throw ImportValidationException(
        'Invalid amount "$raw". Enter a positive number.',
      );
    }
    return money;
  }

  int _resolveCategory(
    String name,
    String type,
    List<Category> categories,
    int lineNo,
  ) {
    if (name.isEmpty) {
      return _fallbackCategory(type, categories, lineNo);
    }
    final lower = name.toLowerCase();
    // Exact match first
    var cat = categories
        .where((c) => c.kind == type && c.name.toLowerCase() == lower)
        .firstOrNull;
    // Partial match
    cat ??= categories
        .where((c) => c.kind == type && c.name.toLowerCase().contains(lower))
        .firstOrNull;
    // Cross-type partial match (category exists but under wrong type)
    cat ??= categories.where((c) => c.name.toLowerCase() == lower).firstOrNull;
    return cat?.id ?? _fallbackCategory(type, categories, lineNo);
  }

  int _fallbackCategory(String type, List<Category> categories, int lineNo) {
    // Prefer 'Other' or 'Other Income' default categories
    final fallback = categories
        .where(
          (c) => c.kind == type && c.name.toLowerCase().startsWith('other'),
        )
        .firstOrNull;
    final any = categories.where((c) => c.kind == type).firstOrNull;
    if (fallback != null) return fallback.id;
    if (any != null) return any.id;
    throw ImportValidationException(
      'No "$type" categories exist in the database. '
      'Create at least one category first.',
    );
  }

  String _buildKey(
    String date,
    String time,
    String type,
    String amount,
    String category,
    String title,
  ) {
    return 'import:$date:$time:$type:$amount:$category:$title'
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), '_');
  }

  Future<List<Category>> _allCategories() {
    return _db.select(_db.categories).get();
  }
}

// ─── Internal transfer object ─────────────────────────────────────────────────

class _ParsedRow {
  const _ParsedRow({
    required this.amount,
    required this.type,
    required this.categoryId,
    required this.title,
    required this.note,
    required this.occurredAt,
    required this.idempotencyKey,
  });

  final Money amount;
  final String type;
  final int categoryId;
  final String title;
  final String? note;
  final DateTime occurredAt;
  final String idempotencyKey;
}
