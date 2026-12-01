import '../../../core/database/app_database.dart';
import '../../../core/utilities/money.dart';

class TransactionDayGroup {
  const TransactionDayGroup({required this.day, required this.transactions});

  final DateTime day;
  final List<Transaction> transactions;

  Money get expenseTotal {
    final total = transactions
        .where((t) => t.type == 'expense')
        .fold<int>(0, (sum, t) => sum + t.amountMinor);
    return Money.fromMinorUnits(total);
  }

  Money get incomeTotal {
    final total = transactions
        .where((t) => t.type == 'income')
        .fold<int>(0, (sum, t) => sum + t.amountMinor);
    return Money.fromMinorUnits(total);
  }

  Money get netTotal =>
      Money.fromMinorUnits(incomeTotal.minorUnits - expenseTotal.minorUnits);
}

/// Groups transactions by local calendar day, newest first.
List<TransactionDayGroup> groupTransactionsByDay(
  List<Transaction> transactions,
) {
  final map = <DateTime, List<Transaction>>{};
  for (final tx in transactions) {
    final local = tx.occurredAt.toLocal();
    final day = DateTime(local.year, local.month, local.day);
    map.putIfAbsent(day, () => []).add(tx);
  }

  final days = map.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final day in days)
      TransactionDayGroup(
        day: day,
        transactions: map[day]!
          ..sort((a, b) {
            final byTime = b.occurredAt.compareTo(a.occurredAt);
            return byTime != 0 ? byTime : b.id.compareTo(a.id);
          }),
      ),
  ];
}

List<Transaction> filterTransactions({
  required List<Transaction> transactions,
  String? type,
  String titleQuery = '',
  int? year,
  int? month,
  Map<int, Category>? categoriesById,
}) {
  final query = titleQuery.trim().toLowerCase();
  return transactions.where((tx) {
    if (type != null && tx.type != type) return false;
    if (query.isNotEmpty) {
      final matchesTitle = tx.title.toLowerCase().contains(query);
      final matchesNote = (tx.note ?? '').toLowerCase().contains(query);
      final catName = categoriesById?[tx.categoryId]?.name.toLowerCase() ?? '';
      final matchesCategory = catName.contains(query);
      if (!matchesTitle && !matchesNote && !matchesCategory) {
        return false;
      }
    }
    if (year != null && month != null) {
      final local = tx.occurredAt.toLocal();
      if (local.year != year || local.month != month) return false;
    }
    return true;
  }).toList();
}

Money sumByType(List<Transaction> transactions, String type) {
  final total = transactions
      .where((t) => t.type == type)
      .fold<int>(0, (sum, t) => sum + t.amountMinor);
  return Money.fromMinorUnits(total);
}
