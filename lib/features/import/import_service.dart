// lib/features/import/import_service.dart
//
// Parses CSV, JSON, and XLSX (Excel) transaction files and imports them
// atomically into the local database. Only LKR transactions are accepted.
//
// Architecture: depends on AppDatabase and CategoryRepository.
// Does NOT overwrite budgets, reminders, categories, or settings.

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:excel/excel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/database/app_database.dart';
import '../../core/database/database_provider.dart';
import '../../core/utilities/money.dart';
import '../categories/data/category_providers.dart';
import '../categories/data/category_repository.dart';
import 'import_models.dart';

// ─── Provider ────────────────────────────────────────────────────────────────

final importServiceProvider = Provider<ImportService>((ref) {
  return ImportService(
    ref.watch(appDatabaseProvider),
    ref.watch(categoryRepositoryProvider),
  );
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

class ImportService {
  ImportService(this._db, this._categoryRepo);

  final AppDatabase _db;
  final CategoryRepository _categoryRepo;

  // ── Preview & Validation ──────────────────────────────────────────────────

  /// Generates a preview of the file contents without modifying the database.
  Future<ImportPreview> previewFile(String path) async {
    final ext = path.split('.').last.toLowerCase();
    final categories = await _allCategories();

    List<_ParsedRow> rows;
    String? sheetName;

    if (ext == 'json') {
      final res = await _parseJsonRows(path, categories);
      rows = res.rows;
    } else if (ext == 'csv') {
      final res = await _parseCsvRows(path, categories);
      rows = res.rows;
    } else if (ext == 'xlsx' || ext == 'xls') {
      final res = await _parseXlsxRows(path, categories);
      rows = res.rows;
      sheetName = res.sheetName;
    } else {
      throw const ImportValidationException(
        'Unsupported file type. Choose a .xlsx, .csv, or .json file.',
      );
    }

    var expenseCount = 0;
    var incomeCount = 0;
    var totalExpenseMinor = 0;
    var totalIncomeMinor = 0;
    final catCount = <String, int>{};
    final catMinor = <String, int>{};
    DateTime? earliest;
    DateTime? latest;

    for (final r in rows) {
      if (r.type == 'expense') {
        expenseCount++;
        totalExpenseMinor += r.amount.minorUnits;
      } else {
        incomeCount++;
        totalIncomeMinor += r.amount.minorUnits;
      }

      catCount[r.categoryName] = (catCount[r.categoryName] ?? 0) + 1;
      catMinor[r.categoryName] =
          (catMinor[r.categoryName] ?? 0) + r.amount.minorUnits;

      if (earliest == null || r.occurredAt.isBefore(earliest)) {
        earliest = r.occurredAt;
      }
      if (latest == null || r.occurredAt.isAfter(latest)) {
        latest = r.occurredAt;
      }
    }

    final catSummaries =
        catCount.entries.map((e) {
          return ImportCategorySummary(
            name: e.key,
            count: e.value,
            totalAmount: Money.fromMinorUnits(catMinor[e.key] ?? 0),
          );
        }).toList()..sort(
          (a, b) =>
              b.totalAmount.minorUnits.compareTo(a.totalAmount.minorUnits),
        );

    return ImportPreview(
      totalRows: rows.length,
      expenseCount: expenseCount,
      incomeCount: incomeCount,
      totalExpenseAmount: Money.fromMinorUnits(totalExpenseMinor),
      totalIncomeAmount: Money.fromMinorUnits(totalIncomeMinor),
      categorySummaries: catSummaries,
      earliestDate: earliest,
      latestDate: latest,
      sheetName: sheetName,
    );
  }

  // ── Import Execution ──────────────────────────────────────────────────────

  /// Imports transactions atomically into SQLite.
  Future<ImportResult> importFile(String path) async {
    final ext = path.split('.').last.toLowerCase();
    final categories = await _allCategories();

    List<_ParsedRow> rows2import;
    List<String> errors = [];

    if (ext == 'json') {
      final res = await _parseJsonRows(path, categories);
      rows2import = res.rows;
      errors.addAll(res.errors);
    } else if (ext == 'csv') {
      final res = await _parseCsvRows(path, categories);
      rows2import = res.rows;
      errors.addAll(res.errors);
    } else if (ext == 'xlsx' || ext == 'xls') {
      final res = await _parseXlsxRows(path, categories);
      rows2import = res.rows;
      errors.addAll(res.errors);
    } else {
      throw const ImportValidationException(
        'Unsupported file type. Choose a .xlsx, .csv, or .json file.',
      );
    }

    // Resolve or create categories before inserting rows
    final updatedCategories = await _ensureCategoriesExist(rows2import);
    final mappedRows = rows2import.map((r) {
      final catId = updatedCategories[r.categoryName] ?? r.categoryId;
      return r.copyWith(categoryId: catId);
    }).toList();

    final result = await _insertRows(mappedRows);

    return ImportResult(
      importedCount: result.importedCount,
      duplicateCount: result.duplicateCount,
      errors: [...result.errors, ...errors],
      totalExpenseAmount: result.totalExpenseAmount,
      totalIncomeAmount: result.totalIncomeAmount,
      categorySummaries: result.categorySummaries,
    );
  }

  // ── XLSX Parsing ──────────────────────────────────────────────────────────

  Future<_ParseRowsResult> _parseXlsxRows(
    String path,
    List<Category> categories,
  ) async {
    final bytes = await File(path).readAsBytes();
    final fileHash = md5.convert(bytes).toString().substring(0, 12);

    Excel excel;
    try {
      excel = Excel.decodeBytes(bytes);
    } catch (e) {
      throw ImportValidationException('Could not read Excel file: $e');
    }

    // Look for 'Money Manager' sheet or use first sheet
    Sheet? sheet;
    String? foundSheetName;
    if (excel.tables.containsKey('Money Manager')) {
      sheet = excel.tables['Money Manager'];
      foundSheetName = 'Money Manager';
    } else if (excel.tables.isNotEmpty) {
      foundSheetName = excel.tables.keys.first;
      sheet = excel.tables[foundSheetName];
    }

    if (sheet == null || sheet.rows.isEmpty) {
      throw const ImportValidationException(
        'The Excel sheet contains no data.',
      );
    }

    final rawHeader = sheet.rows.first;
    final headerStrings = rawHeader
        .map((c) => _cellToString(c?.value))
        .toList();

    // Map columns by position and by header name
    final colMap = _resolveXlsxColumns(headerStrings);

    final rows2import = <_ParsedRow>[];
    final errors = <String>[];

    for (var i = 1; i < sheet.rows.length; i++) {
      final row = sheet.rows[i];
      final lineNo = i + 1; // 1-indexed

      // Skip empty rows
      if (row.every((c) => c == null || _cellToString(c.value).isEmpty)) {
        continue;
      }

      try {
        final parsed = _parseXlsxRow(row, colMap, categories, lineNo, fileHash);
        rows2import.add(parsed);
      } on ForeignCurrencyException {
        rethrow;
      } catch (e) {
        errors.add(
          'Row $lineNo: ${e is ImportValidationException ? e.message : e.toString()}',
        );
      }
    }

    if (rows2import.isEmpty && errors.isEmpty) {
      throw const ImportValidationException(
        'The Excel file contains only headers and no data rows.',
      );
    }

    return _ParseRowsResult(
      rows: rows2import,
      errors: errors,
      sheetName: foundSheetName,
    );
  }

  _XlsxColMap _resolveXlsxColumns(List<String> header) {
    int? dateIdx;
    int? accIdx;
    int? catIdx;
    int? subcatIdx;
    int? noteIdx;
    int? lkrIdx;
    int? typeIdx;
    int? tagIdx;
    int? descIdx;
    int? amountIdx;
    int? currIdx;

    for (var i = 0; i < header.length; i++) {
      final h = header[i].trim().toLowerCase();
      if (h == 'date' && dateIdx == null) {
        dateIdx = i;
      } else if (h == 'account' && accIdx == null) {
        accIdx = i; // First Account column is source account
      } else if (h == 'category' && catIdx == null) {
        catIdx = i;
      } else if ((h == 'subcategory' || h == 'sub category') &&
          subcatIdx == null) {
        subcatIdx = i;
      } else if (h == 'note' && noteIdx == null) {
        noteIdx = i;
      } else if (h == 'lkr' && lkrIdx == null) {
        lkrIdx = i;
      } else if ((h == 'income/expense' || h == 'type') && typeIdx == null) {
        typeIdx = i;
      } else if (h == 'tag' && tagIdx == null) {
        tagIdx = i;
      } else if (h == 'description' && descIdx == null) {
        descIdx = i;
      } else if (h == 'amount' && amountIdx == null) {
        amountIdx = i;
      } else if (h == 'currency' && currIdx == null) {
        currIdx = i;
      }
    }

    // Positional fallback if headers match the known 12-column layout
    if (header.length >= 10 && dateIdx == null) {
      dateIdx = 0;
      accIdx = 1;
      catIdx = 2;
      subcatIdx = 3;
      noteIdx = 4;
      lkrIdx = 5;
      typeIdx = 6;
      tagIdx = 7;
      descIdx = 8;
      amountIdx = 9;
      if (header.length >= 11) currIdx = 10;
    }

    if (dateIdx == null || (lkrIdx == null && amountIdx == null)) {
      throw const ImportValidationException(
        'Excel file is missing required Date and Amount columns.',
      );
    }

    return _XlsxColMap(
      dateIdx: dateIdx,
      accountIdx: accIdx,
      categoryIdx: catIdx,
      subcategoryIdx: subcatIdx,
      noteIdx: noteIdx,
      lkrIdx: lkrIdx,
      typeIdx: typeIdx,
      tagIdx: tagIdx,
      descriptionIdx: descIdx,
      amountIdx: amountIdx,
      currencyIdx: currIdx,
    );
  }

  _ParsedRow _parseXlsxRow(
    List<Data?> row,
    _XlsxColMap col,
    List<Category> categories,
    int lineNo,
    String fileHash,
  ) {
    String cellAt(int? idx) {
      if (idx == null || idx >= row.length || row[idx] == null) return '';
      return _cellToString(row[idx]?.value).trim();
    }

    // 1. Currency validation
    if (col.currencyIdx != null) {
      final curr = cellAt(col.currencyIdx).toUpperCase();
      if (curr.isNotEmpty && curr != AppConstants.defaultCurrencyCode) {
        throw ForeignCurrencyException(curr);
      }
    }

    // 2. Amount and LKR columns agreement check
    final lkrRaw = cellAt(col.lkrIdx);
    final amountRaw = cellAt(col.amountIdx);
    final amountStr = lkrRaw.isNotEmpty ? lkrRaw : amountRaw;

    if (lkrRaw.isNotEmpty && amountRaw.isNotEmpty) {
      final lkrVal = double.tryParse(lkrRaw.replaceAll(',', ''));
      final amtVal = double.tryParse(amountRaw.replaceAll(',', ''));
      if (lkrVal != null && amtVal != null && (lkrVal - amtVal).abs() > 0.009) {
        throw ImportValidationException(
          'LKR column ($lkrRaw) and Amount column ($amountRaw) disagree.',
        );
      }
    }

    final amount = _parseAmount(amountStr, lineNo);

    // 3. Date parsing
    final dateCell = col.dateIdx != null && col.dateIdx! < row.length
        ? row[col.dateIdx!]?.value
        : null;
    final occurredAt = _parseXlsxDate(dateCell, lineNo);

    // 4. Type parsing
    final typeRaw = cellAt(col.typeIdx).toLowerCase();
    final type = typeRaw.isEmpty ? 'expense' : _parseType(typeRaw, lineNo);

    // 5. Category
    final categoryName = cellAt(col.categoryIdx);
    final categoryId = _resolveCategory(categoryName, type, categories, lineNo);

    // 6. Note, Description, Subcategory, Account
    final note = cellAt(col.noteIdx);
    final desc = cellAt(col.descriptionIdx);
    final subcat = cellAt(col.subcategoryIdx);

    // Compose title and note cleanly without putting source account into notes
    String title = '';
    if (desc.isNotEmpty) {
      title = desc;
    } else if (subcat.isNotEmpty) {
      title = subcat;
    } else if (note.isNotEmpty) {
      title = note;
    }

    final noteParts = <String>[];
    if (note.isNotEmpty && note != title) {
      noteParts.add(note);
    } else if (note.isNotEmpty && title != note) {
      noteParts.add(note);
    }
    if (subcat.isNotEmpty && subcat != title) {
      noteParts.add('Subcategory: $subcat');
    }

    final finalNote = noteParts.isNotEmpty
        ? noteParts.join(' • ')
        : (note.isNotEmpty ? note : null);

    // Idempotency key distinguishes rows within file (lineNo) and file identity
    final key = 'xlsx:$fileHash:$lineNo';

    return _ParsedRow(
      amount: amount,
      type: type,
      categoryId: categoryId,
      categoryName: categoryName.isNotEmpty ? categoryName : 'Other',
      title: title.isEmpty ? '—' : title,
      note: finalNote,
      occurredAt: occurredAt,
      idempotencyKey: key,
    );
  }

  DateTime _parseXlsxDate(CellValue? cellValue, int lineNo) {
    if (cellValue == null) {
      throw ImportValidationException('Row $lineNo: Date is missing.');
    }
    if (cellValue is DateTimeCellValue) {
      return cellValue.asDateTimeLocal();
    }
    if (cellValue is DateCellValue) {
      return cellValue.asDateTimeLocal();
    }
    if (cellValue is DoubleCellValue) {
      // Excel serial date number
      return _excelSerialToDateTime(cellValue.value);
    }
    if (cellValue is IntCellValue) {
      return _excelSerialToDateTime(cellValue.value.toDouble());
    }

    final str = cellValue.toString().trim();
    final doubleVal = double.tryParse(str);
    if (doubleVal != null && doubleVal > 1000) {
      return _excelSerialToDateTime(doubleVal);
    }

    return _parseDateTime(str, '', lineNo);
  }

  DateTime _excelSerialToDateTime(double serial) {
    // Excel leap year bug: 1899-12-30 base
    final base = DateTime(1899, 12, 30);
    final days = serial.floor();
    final fraction = serial - days;
    final totalMicros = (fraction * 86400 * 1000000).round();
    return base
        .add(Duration(days: days))
        .add(Duration(microseconds: totalMicros));
  }

  String _cellToString(CellValue? val) {
    if (val == null) return '';
    if (val is TextCellValue) return val.value.text ?? '';
    if (val is DoubleCellValue) {
      if (val.value % 1 == 0) return val.value.toInt().toString();
      return val.value.toString();
    }
    if (val is IntCellValue) return val.value.toString();
    if (val is DateCellValue) return val.asDateTimeLocal().toIso8601String();
    if (val is DateTimeCellValue) {
      return val.asDateTimeLocal().toIso8601String();
    }
    if (val is BoolCellValue) return val.value ? 'true' : 'false';
    return val.toString();
  }

  // ── CSV Parsing ───────────────────────────────────────────────────────────

  Future<_ParseRowsResult> _parseCsvRows(
    String path,
    List<Category> categories,
  ) async {
    final bytes = await File(path).readAsBytes();
    final content = utf8.decode(bytes);
    final fileHash = md5.convert(bytes).toString().substring(0, 12);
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

    final col = _mapCsvColumns(header);
    _checkCsvCurrency(dataRows, header, col);

    final errors = <String>[];
    final rows2import = <_ParsedRow>[];

    for (var i = 0; i < dataRows.length; i++) {
      final row = dataRows[i];
      final lineNo = i + 2;
      try {
        final parsed = _parseCsvRow(row, col, categories, lineNo, fileHash);
        rows2import.add(parsed);
      } on ForeignCurrencyException {
        rethrow;
      } catch (e) {
        errors.add(
          'Row $lineNo: ${e is ImportValidationException ? e.message : e.toString()}',
        );
      }
    }

    return _ParseRowsResult(rows: rows2import, errors: errors);
  }

  // ── JSON Parsing ──────────────────────────────────────────────────────────

  Future<_ParseRowsResult> _parseJsonRows(
    String path,
    List<Category> categories,
  ) async {
    final content = await File(path).readAsString();
    dynamic parsed;
    try {
      parsed = jsonDecode(content);
    } catch (_) {
      throw const ImportValidationException('The JSON file is not valid JSON.');
    }

    List<dynamic> rawList;
    if (parsed is List) {
      rawList = parsed;
    } else if (parsed is Map<String, dynamic>) {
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

    return _ParseRowsResult(rows: rows2import, errors: errors);
  }

  // ── CSV Helpers ───────────────────────────────────────────────────────────

  List<List<String>> _parseCsv(String content) {
    final rows = <List<String>>[];
    final lines = <String>[];

    final buffer = StringBuffer();
    bool inQuotes = false;
    for (var i = 0; i < content.length; i++) {
      final ch = content[i];
      if (ch == '"') {
        if (inQuotes && i + 1 < content.length && content[i + 1] == '"') {
          buffer.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
          buffer.write(ch);
        }
      } else if ((ch == '\r' || ch == '\n') && !inQuotes) {
        if (ch == '\r' && i + 1 < content.length && content[i + 1] == '\n') {
          i++;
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
        i++;
        final sb = StringBuffer();
        while (i < line.length) {
          if (line[i] == '"') {
            if (i + 1 < line.length && line[i + 1] == '"') {
              sb.write('"');
              i += 2;
            } else {
              i++;
              break;
            }
          } else {
            sb.write(line[i]);
            i++;
          }
        }
        fields.add(sb.toString());
        if (i < line.length && line[i] == ',') i++;
      } else {
        final start = i;
        while (i < line.length && line[i] != ',') {
          i++;
        }
        fields.add(line.substring(start, i));
        if (i < line.length) i++;
      }
    }
    return fields;
  }

  Map<String, int> _mapCsvColumns(List<String> header) {
    final aliases = <String, List<String>>{
      'date': ['date'],
      'time': ['time'],
      'type': ['type', 'income/expense'],
      'amount': ['amount', 'amount_lkr', 'amount (lkr)', 'lkr'],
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
    if (currencyIdx == null) return;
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
    String fileHash,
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

    final key = 'csv:$fileHash:$lineNo';

    return _ParsedRow(
      amount: amount,
      type: type,
      categoryId: categoryId,
      categoryName: categoryRaw.isNotEmpty ? categoryRaw : 'Other',
      title: title.isEmpty ? '—' : title,
      note: note.isEmpty ? null : note,
      occurredAt: occurredAt,
      idempotencyKey: key,
    );
  }

  // ── JSON Row Parsing ──────────────────────────────────────────────────────

  _ParsedRow _parseJsonItem(
    Map<String, dynamic> item,
    List<Category> categories,
    int itemNo,
  ) {
    int? amountMinor;
    if (item.containsKey('amountMinor')) {
      final v = item['amountMinor'];
      if (v is int) {
        amountMinor = v;
      } else {
        throw const ImportValidationException(
          '"amountMinor" must be an integer.',
        );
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

    final occurredAtRaw = item['occurredAt'] as String?;
    if (occurredAtRaw == null || occurredAtRaw.isEmpty) {
      throw const ImportValidationException('Missing "occurredAt" field.');
    }
    DateTime occurredAt;
    try {
      occurredAt = DateTime.parse(occurredAtRaw).toLocal();
    } catch (_) {
      throw ImportValidationException(
        'Invalid "occurredAt" date: "$occurredAtRaw". Use ISO 8601 format.',
      );
    }

    int categoryId;
    String categoryName = '';
    if (item.containsKey('categoryId') && item['categoryId'] is int) {
      final id = item['categoryId'] as int;
      final cat = categories.where((c) => c.id == id).firstOrNull;
      if (cat == null) {
        categoryId = _fallbackCategory(type, categories, itemNo);
        categoryName = 'Other';
      } else {
        categoryId = cat.id;
        categoryName = cat.name;
      }
    } else {
      categoryName = item['category'] as String? ?? '';
      categoryId = _resolveCategory(categoryName, type, categories, itemNo);
    }

    final title = (item['title'] as String? ?? '').trim();
    final note = item['note'] as String?;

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
      categoryName: categoryName.isNotEmpty ? categoryName : 'Other',
      title: title.isEmpty ? '—' : title,
      note: note?.trim().isEmpty == true ? null : note?.trim(),
      occurredAt: occurredAt,
      idempotencyKey: key,
    );
  }

  // ── Category Provisioning ─────────────────────────────────────────────────

  /// Ensures imported categories (e.g., '🍜 Food', '🚖 Transport') exist in DB.
  /// Preserves category names and emojis.
  Future<Map<String, int>> _ensureCategoriesExist(List<_ParsedRow> rows) async {
    final existing = await _allCategories();
    final map = <String, int>{};
    for (final c in existing) {
      map[c.name] = c.id;
    }

    final missing = <String, String>{}; // name -> type
    for (final r in rows) {
      if (r.categoryName.isNotEmpty &&
          r.categoryName != 'Other' &&
          !map.containsKey(r.categoryName)) {
        // Also check case-insensitive match
        final match = existing
            .where((c) => c.name.toLowerCase() == r.categoryName.toLowerCase())
            .firstOrNull;
        if (match != null) {
          map[r.categoryName] = match.id;
        } else {
          missing[r.categoryName] = r.type;
        }
      }
    }

    for (final entry in missing.entries) {
      final iconName = entry.value == 'income' ? 'payments' : 'local_mall';
      final color = entry.value == 'income' ? 0xFF40DFB4 : 0xFF7845EC;
      final newId = await _categoryRepo.create(
        name: entry.key,
        kind: entry.value,
        iconName: iconName,
        colorValue: color,
      );
      map[entry.key] = newId;
    }

    return map;
  }

  // ── Atomic DB insert ──────────────────────────────────────────────────────

  Future<ImportResult> _insertRows(List<_ParsedRow> rows) async {
    if (rows.isEmpty) {
      return const ImportResult(importedCount: 0, duplicateCount: 0);
    }

    final existing = await _db.select(_db.transactions).get();
    final existingKeys = existing
        .map((t) => t.idempotencyKey)
        .whereType<String>()
        .toSet();

    var imported = 0;
    var duplicates = 0;
    var totalExpenseMinor = 0;
    var totalIncomeMinor = 0;
    final catCount = <String, int>{};
    final catMinor = <String, int>{};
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

          if (row.type == 'expense') {
            totalExpenseMinor += row.amount.minorUnits;
          } else {
            totalIncomeMinor += row.amount.minorUnits;
          }

          catCount[row.categoryName] = (catCount[row.categoryName] ?? 0) + 1;
          catMinor[row.categoryName] =
              (catMinor[row.categoryName] ?? 0) + row.amount.minorUnits;
        } catch (e) {
          errors.add('Failed to insert row (${row.idempotencyKey}): $e');
          rethrow;
        }
      }
    });

    final catSummaries =
        catCount.entries.map((e) {
          return ImportCategorySummary(
            name: e.key,
            count: e.value,
            totalAmount: Money.fromMinorUnits(catMinor[e.key] ?? 0),
          );
        }).toList()..sort(
          (a, b) =>
              b.totalAmount.minorUnits.compareTo(a.totalAmount.minorUnits),
        );

    return ImportResult(
      importedCount: imported,
      duplicateCount: duplicates,
      errors: errors,
      totalExpenseAmount: Money.fromMinorUnits(totalExpenseMinor),
      totalIncomeAmount: Money.fromMinorUnits(totalIncomeMinor),
      categorySummaries: catSummaries,
    );
  }

  // ── Shared Validation Helpers ─────────────────────────────────────────────

  DateTime _parseDateTime(String dateStr, String timeStr, int lineNo) {
    if (dateStr.isEmpty) {
      throw ImportValidationException('Date is required.');
    }
    final iso = DateTime.tryParse(
      '${dateStr}T${timeStr.isEmpty ? '00:00:00' : timeStr}',
    );
    if (iso != null) return iso.toLocal();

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
        } catch (_) {}
      }
    }
    throw ImportValidationException(
      'Unrecognised date format "$dateStr". Use yyyy-MM-dd.',
    );
  }

  String _parseType(String raw, int lineNo) {
    final lower = raw.trim().toLowerCase();
    if (lower == 'expense' || lower == 'income') return lower;
    if (lower == 'debit' || lower == 'dr' || lower == 'exp') return 'expense';
    if (lower == 'credit' || lower == 'cr' || lower == 'inc') return 'income';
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
    var cat = categories
        .where((c) => c.kind == type && c.name.toLowerCase() == lower)
        .firstOrNull;
    cat ??= categories
        .where((c) => c.kind == type && c.name.toLowerCase().contains(lower))
        .firstOrNull;
    cat ??= categories.where((c) => c.name.toLowerCase() == lower).firstOrNull;
    return cat?.id ?? _fallbackCategory(type, categories, lineNo);
  }

  int _fallbackCategory(String type, List<Category> categories, int lineNo) {
    final fallback = categories
        .where(
          (c) => c.kind == type && c.name.toLowerCase().startsWith('other'),
        )
        .firstOrNull;
    final any = categories.where((c) => c.kind == type).firstOrNull;
    if (fallback != null) return fallback.id;
    if (any != null) return any.id;
    throw ImportValidationException(
      'No "$type" categories exist in the database.',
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

// ─── Internal Transfer Classes ────────────────────────────────────────────────

class _ParseRowsResult {
  const _ParseRowsResult({
    required this.rows,
    required this.errors,
    this.sheetName,
  });

  final List<_ParsedRow> rows;
  final List<String> errors;
  final String? sheetName;
}

class _XlsxColMap {
  const _XlsxColMap({
    required this.dateIdx,
    required this.accountIdx,
    required this.categoryIdx,
    required this.subcategoryIdx,
    required this.noteIdx,
    required this.lkrIdx,
    required this.typeIdx,
    required this.tagIdx,
    required this.descriptionIdx,
    required this.amountIdx,
    required this.currencyIdx,
  });

  final int? dateIdx;
  final int? accountIdx;
  final int? categoryIdx;
  final int? subcategoryIdx;
  final int? noteIdx;
  final int? lkrIdx;
  final int? typeIdx;
  final int? tagIdx;
  final int? descriptionIdx;
  final int? amountIdx;
  final int? currencyIdx;
}

class _ParsedRow {
  const _ParsedRow({
    required this.amount,
    required this.type,
    required this.categoryId,
    required this.categoryName,
    required this.title,
    required this.note,
    required this.occurredAt,
    required this.idempotencyKey,
  });

  final Money amount;
  final String type;
  final int categoryId;
  final String categoryName;
  final String title;
  final String? note;
  final DateTime occurredAt;
  final String idempotencyKey;

  _ParsedRow copyWith({int? categoryId}) {
    return _ParsedRow(
      amount: amount,
      type: type,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName,
      title: title,
      note: note,
      occurredAt: occurredAt,
      idempotencyKey: idempotencyKey,
    );
  }
}
