import '../../../core/database/app_database.dart';
import '../../../core/utilities/money.dart';

class CategorySpend {
  const CategorySpend({
    required this.categoryId,
    required this.categoryName,
    required this.colorValue,
    required this.amount,
    required this.percent,
  });

  final int categoryId;
  final String categoryName;
  final int colorValue;
  final Money amount;
  final double percent;
}

class ReportSummary {
  const ReportSummary({
    required this.income,
    required this.expense,
    required this.expenseBreakdown,
    required this.incomeBreakdown,
  });

  final Money income;
  final Money expense;
  final List<CategorySpend> expenseBreakdown;
  final List<CategorySpend> incomeBreakdown;

  Money get net => Money.fromMinorUnits(income.minorUnits - expense.minorUnits);
}

ReportSummary buildReportSummary({
  required List<Transaction> transactions,
  required Map<int, Category> categoriesById,
}) {
  var incomeMinor = 0;
  var expenseMinor = 0;
  final expenseByCat = <int, int>{};
  final incomeByCat = <int, int>{};

  for (final tx in transactions) {
    if (tx.type == 'expense') {
      expenseMinor += tx.amountMinor;
      expenseByCat[tx.categoryId] =
          (expenseByCat[tx.categoryId] ?? 0) + tx.amountMinor;
    } else if (tx.type == 'income') {
      incomeMinor += tx.amountMinor;
      incomeByCat[tx.categoryId] =
          (incomeByCat[tx.categoryId] ?? 0) + tx.amountMinor;
    }
  }

  List<CategorySpend> breakdown(Map<int, int> byCat, int total) {
    final items = <CategorySpend>[];
    byCat.forEach((id, amount) {
      final category = categoriesById[id];
      items.add(
        CategorySpend(
          categoryId: id,
          categoryName: category?.name ?? 'Unknown',
          colorValue: category?.colorValue ?? 0xFF74738A,
          amount: Money.fromMinorUnits(amount),
          percent: total == 0 ? 0 : (amount / total) * 100,
        ),
      );
    });
    items.sort((a, b) => b.amount.minorUnits.compareTo(a.amount.minorUnits));
    return items;
  }

  return ReportSummary(
    income: Money.fromMinorUnits(incomeMinor),
    expense: Money.fromMinorUnits(expenseMinor),
    expenseBreakdown: breakdown(expenseByCat, expenseMinor),
    incomeBreakdown: breakdown(incomeByCat, incomeMinor),
  );
}
