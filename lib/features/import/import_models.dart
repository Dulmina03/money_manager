// lib/features/import/import_models.dart

import '../../core/utilities/money.dart';

/// Represents a mapping from a CSV/JSON/XLSX source field to a transaction property.
class ColumnMapping {
  const ColumnMapping(this.sourceField, this.targetField);
  final String sourceField;
  final String targetField; // 'amount' | 'type' | 'category' | 'title' | 'note' | 'date' | 'time'
}

/// Category breakdown summary item in import preview/result.
class ImportCategorySummary {
  const ImportCategorySummary({
    required this.name,
    required this.count,
    required this.totalAmount,
  });

  final String name;
  final int count;
  final Money totalAmount;
}

/// Preview of parsed transactions before database commitment.
class ImportPreview {
  const ImportPreview({
    required this.totalRows,
    required this.expenseCount,
    required this.incomeCount,
    required this.totalExpenseAmount,
    required this.totalIncomeAmount,
    required this.categorySummaries,
    required this.earliestDate,
    required this.latestDate,
    this.errors = const [],
    this.sheetName,
  });

  final int totalRows;
  final int expenseCount;
  final int incomeCount;
  final Money totalExpenseAmount;
  final Money totalIncomeAmount;
  final List<ImportCategorySummary> categorySummaries;
  final DateTime? earliestDate;
  final DateTime? latestDate;
  final List<String> errors;
  final String? sheetName;

  bool get hasErrors => errors.isNotEmpty;
  bool get isEmpty => totalRows == 0;
}

/// Summary returned after an import operation.
class ImportResult {
  const ImportResult({
    required this.importedCount,
    required this.duplicateCount,
    this.errors = const [],
    this.totalExpenseAmount,
    this.totalIncomeAmount,
    this.categorySummaries = const [],
  });

  final int importedCount;
  final int duplicateCount;
  final List<String> errors;
  final Money? totalExpenseAmount;
  final Money? totalIncomeAmount;
  final List<ImportCategorySummary> categorySummaries;

  bool get hasErrors => errors.isNotEmpty;
  bool get isEmpty => importedCount == 0 && duplicateCount == 0;
}
