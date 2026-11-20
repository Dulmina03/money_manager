import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utilities/money.dart';
import '../../../shared/widgets/empty_state.dart';
import '../data/transaction_providers.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  int _viewIndex = 0;
  int _filterIndex = 0;

  @override
  Widget build(BuildContext context) {
    final asyncTx = ref.watch(allTransactionsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Transactions')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(
                  value: 0,
                  label: Text('List'),
                  icon: Icon(Icons.view_list_rounded),
                ),
                ButtonSegment(
                  value: 1,
                  label: Text('Calendar'),
                  icon: Icon(Icons.calendar_month_rounded),
                ),
              ],
              selected: {_viewIndex},
              onSelectionChanged: (value) {
                setState(() => _viewIndex = value.first);
              },
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Wrap(
              spacing: AppSpacing.sm,
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: _filterIndex == 0,
                  onSelected: (_) => setState(() => _filterIndex = 0),
                ),
                ChoiceChip(
                  label: const Text('Expense'),
                  selected: _filterIndex == 1,
                  onSelected: (_) => setState(() => _filterIndex = 1),
                ),
                ChoiceChip(
                  label: const Text('Income'),
                  selected: _filterIndex == 2,
                  onSelected: (_) => setState(() => _filterIndex = 2),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: _viewIndex == 1
                ? const EmptyState(
                    title: 'Calendar coming next',
                    message: 'Month markers and day totals will arrive in the calendar milestone. Your list already uses the same database.',
                    icon: Icons.calendar_today_outlined,
                  )
                : asyncTx.when(
                    data: (items) {
                      final filtered = items.where((tx) {
                        if (_filterIndex == 1) return tx.type == 'expense';
                        if (_filterIndex == 2) return tx.type == 'income';
                        return true;
                      }).toList();

                      if (filtered.isEmpty) {
                        return const EmptyState(
                          title: 'No transactions yet',
                          message: 'Tap + to add your first expense or income.',
                          icon: Icons.receipt_long_outlined,
                        );
                      }

                      return ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          0,
                          AppSpacing.lg,
                          AppSpacing.xxxl,
                        ),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, index) {
                          final tx = filtered[index];
                          return _TransactionTile(transaction: tx);
                        },
                      );
                    },
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (error, _) => EmptyState(
                      title: 'Could not load transactions',
                      message: error.toString(),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _TransactionTile extends ConsumerWidget {
  const _TransactionTile({required this.transaction});

  final Transaction transaction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isExpense = transaction.type == 'expense';
    final amount = Money.fromMinorUnits(transaction.amountMinor);
    final when = DateFormat('MMM d • h:mm a')
        .format(transaction.occurredAt.toLocal());

    return Dismissible(
      key: ValueKey(transaction.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        ),
        child: const Icon(Icons.delete_outline, color: AppColors.error),
      ),
      confirmDismiss: (_) async {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Delete transaction?'),
            content: const Text('This cannot be undone.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
        return confirmed ?? false;
      },
      onDismissed: (_) async {
        await ref.read(transactionRepositoryProvider).delete(transaction.id);
        final now = DateTime.now();
        ref.invalidate(
          monthSummaryProvider((year: now.year, month: now.month)),
        );
      },
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          onTap: () =>
              context.push('${AppRoutes.addTransaction}/${transaction.id}'),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor:
                      (isExpense ? AppColors.expense : AppColors.mint)
                          .withValues(alpha: 0.18),
                  child: Icon(
                    isExpense
                        ? Icons.arrow_upward_rounded
                        : Icons.arrow_downward_rounded,
                    color: isExpense ? AppColors.expense : AppColors.mint,
                    size: 18,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        transaction.title,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      Text(when, style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
                Text(
                  '${isExpense ? '-' : '+'}${amount.format()}',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: isExpense ? AppColors.expense : AppColors.mint,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
