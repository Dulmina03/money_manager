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
  /// Id,Date,Time,Type,Amount_LKR,Currency,Category,Title,Note,Source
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

  /// Escapes a field according to RFC 4180:
  /// If the field contains a comma, newline, carriage return, or double quote,
  /// it is wrapped in double quotes and any internal double quote is doubled.
  static String escapeCsvField(String field) {
    if (field.contains(',') ||
        field.contains('"') ||
        field.contains('\n') ||
        field.contains('\r')) {
      final escaped = field.replaceAll('"', '""');
      return '"$escaped"';
    }
    return field;
  }
}
