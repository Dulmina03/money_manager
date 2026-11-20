// lib/features/import/import_models.dart

/// Represents a mapping from a CSV/JSON source field to a transaction property.
class ColumnMapping {
  const ColumnMapping(this.sourceField, this.targetField);
  final String sourceField;
  final String targetField; // 'amount' | 'type' | 'category' | 'title' | 'note' | 'date' | 'time'
}

/// Summary returned after an import operation.
class ImportResult {
  const ImportResult({
    required this.importedCount,
    required this.duplicateCount,
    this.errors = const [],
  });

  final int importedCount;
  final int duplicateCount;
  final List<String> errors;

  bool get hasErrors => errors.isNotEmpty;
  bool get isEmpty => importedCount == 0 && duplicateCount == 0;
}
