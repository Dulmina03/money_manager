import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import 'budget_repository.dart';

final budgetRepositoryProvider = Provider<BudgetRepository>((ref) {
  return BudgetRepository(ref.watch(appDatabaseProvider));
});

final monthBudgetsProvider =
    StreamProvider.family<List<Budget>, ({int year, int month})>((ref, key) {
      return ref
          .watch(budgetRepositoryProvider)
          .watchForMonth(year: key.year, month: key.month);
    });
