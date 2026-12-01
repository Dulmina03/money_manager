import 'package:intl/intl.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utilities/money.dart';

/// Service responsible for generating RFC 4180-compliant CSV exports of transactions.
class CsvExportService {
  const CsvExportService();

  /// Exports a list of transactions to CSV format with a header row.
  ///
  /// Columns:
  /// Transaction ID,Date,Time,Type,Amount,Currency,Category,Title,Note,Source
  String generateCsv({
    required List<Transaction> transactions,
    required Map<int, Category> categoriesById,
  }) {
    final buffer = StringBuffer();
    // Header
    buffer.writeln(
      'Transaction ID,Date,Time,Type,Amount,Currency,Category,Title,Note,Source',
    );

    final dateFormat = DateFormat('yyyy-MM-dd');
    final timeFormat = DateFormat('HH:mm:ss');

    for (final tx in transactions) {
      final local = tx.occurredAt.toLocal();
      final categoryName = categoriesById[tx.categoryId]?.name ?? 'Unknown';
      final amountFormatted = Money.fromMinorUnits(tx.amountMinor)
          .format(showSymbol: false);

      final row = [
        tx.id.toString(),
        dateFormat.format(local),
        timeFormat.format(local),
        tx.type,
        amountFormatted,
        AppConstants.defaultCurrencyCode,
        categoryName,
        tx.title,
        tx.note ?? '',
        tx.source,
      ];

      buffer.writeln(row.map(escapeCsvField).join(','));
    }

    return buffer.toString();
  }

  /// Escapes a field according to RFC 4180 and neutralizes spreadsheet formula
  /// injection (`=`, `+`, `-`, `@`, tab, CR) by prefixing with a single quote.
  static String escapeCsvField(String field) {
    final safe = _neutralizeFormulaInjection(field);
    if (safe.contains(',') ||
        safe.contains('"') ||
        safe.contains('\n') ||
        safe.contains('\r')) {
      final escaped = safe.replaceAll('"', '""');
      return '"$escaped"';
    }
    return safe;
  }

  static String _neutralizeFormulaInjection(String field) {
    if (field.isEmpty) return field;
    final first = field.codeUnitAt(0);
    if (first == 0x3D /* = */ ||
        first == 0x2B /* + */ ||
        first == 0x2D /* - */ ||
        first == 0x40 /* @ */ ||
        first == 0x09 /* \t */ ||
        first == 0x0D /* \r */ ) {
      return "'$field";
    }
    return field;
  }
}
