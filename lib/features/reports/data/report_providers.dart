import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../categories/data/category_providers.dart';
import '../../transactions/data/transaction_providers.dart';
import '../domain/report_breakdown.dart';

final monthlyReportSummaryProvider =
    Provider.family<AsyncValue<ReportSummary>, ({int year, int month})>((
      ref,
      key,
    ) {
      final txAsync = ref.watch(monthTransactionsProvider(key));
      final expenseCatsAsync = ref.watch(expenseCategoriesProvider);
      final incomeCatsAsync = ref.watch(incomeCategoriesProvider);

      if (txAsync.isLoading ||
          expenseCatsAsync.isLoading ||
          incomeCatsAsync.isLoading) {
        return const AsyncValue.loading();
      }

      if (txAsync.hasError) {
        return AsyncValue.error(txAsync.error!, txAsync.stackTrace!);
      }
      if (expenseCatsAsync.hasError) {
        return AsyncValue.error(
          expenseCatsAsync.error!,
          expenseCatsAsync.stackTrace!,
        );
      }
      if (incomeCatsAsync.hasError) {
        return AsyncValue.error(
          incomeCatsAsync.error!,
          incomeCatsAsync.stackTrace!,
        );
      }

      final monthTx = txAsync.value ?? const <Transaction>[];
      final categoriesById = <int, Category>{};
      for (final c in expenseCatsAsync.value ?? const <Category>[]) {
        categoriesById[c.id] = c;
      }
      for (final c in incomeCatsAsync.value ?? const <Category>[]) {
        categoriesById[c.id] = c;
      }

      final summary = buildReportSummary(
        transactions: monthTx,
        categoriesById: categoriesById,
      );
      return AsyncValue.data(summary);
    });
