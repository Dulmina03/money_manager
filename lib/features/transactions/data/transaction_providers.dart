import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/utilities/money.dart';
import 'transaction_repository.dart';

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  return TransactionRepository(ref.watch(appDatabaseProvider));
});

final recentTransactionsProvider = StreamProvider<List<Transaction>>((ref) {
  return ref.watch(transactionRepositoryProvider).watchRecent();
});

final allTransactionsProvider = StreamProvider<List<Transaction>>((ref) {
  return ref.watch(transactionRepositoryProvider).watchFiltered();
});

final monthTransactionsProvider =
    StreamProvider.family<List<Transaction>, ({int year, int month})>((
      ref,
      key,
    ) {
      return ref
          .watch(transactionRepositoryProvider)
          .watchForMonth(year: key.year, month: key.month);
    });

class MonthSummary {
  const MonthSummary({required this.income, required this.expense});

  final Money income;
  final Money expense;

  Money get balance =>
      Money.fromMinorUnits(income.minorUnits - expense.minorUnits);
}

final monthSummaryProvider =
    FutureProvider.family<MonthSummary, ({int year, int month})>((
      ref,
      key,
    ) async {
      final repo = ref.watch(transactionRepositoryProvider);
      final totals = await repo.sumForMonthCombined(
        year: key.year,
        month: key.month,
      );
      return MonthSummary(income: totals.income, expense: totals.expense);
    });
