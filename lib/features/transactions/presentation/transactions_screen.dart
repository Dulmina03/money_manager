import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utilities/money.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../calendar/presentation/calendar_view.dart';
import '../../categories/data/category_providers.dart';
import '../data/transaction_providers.dart';
import '../domain/transaction_grouping.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  int _viewIndex = 0;
  int _filterIndex = 0;
  final _searchController = TextEditingController();
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _searchController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String? get _typeFilter {
    if (_filterIndex == 1) return 'expense';
    if (_filterIndex == 2) return 'income';
    return null;
  }

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
    });
  }

  String _dayLabel(DateTime day) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    if (day == today) {
      return 'Today, ${DateFormat('MMM d, yyyy').format(day)}';
    }
    if (day == yesterday) {
      return 'Yesterday, ${DateFormat('MMM d, yyyy').format(day)}';
    }
    return DateFormat('EEE, MMM d, yyyy').format(day);
  }

  @override
  Widget build(BuildContext context) {
    final asyncTx = ref.watch(
      monthTransactionsProvider((year: _month.year, month: _month.month)),
    );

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
          if (_viewIndex == 0) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search title, note, or category',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close),
                          onPressed: _searchController.clear,
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => _shiftMonth(-1),
                    icon: const Icon(Icons.chevron_left),
                    tooltip: 'Previous month',
                  ),
                  Expanded(
                    child: Text(
                      DateFormat('MMMM yyyy').format(_month),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    onPressed: () => _shiftMonth(1),
                    icon: const Icon(Icons.chevron_right),
                    tooltip: 'Next month',
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Wrap(
                spacing: AppSpacing.sm,
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: _filterIndex == 0,
                    selectedColor: context.appColors.lavenderSurface,
                    labelStyle: TextStyle(
                      color: _filterIndex == 0
                          ? context.appColors.primaryAccent
                          : context.appColors.textSecondary,
                      fontWeight: _filterIndex == 0
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                    onSelected: (_) => setState(() => _filterIndex = 0),
                  ),
                  ChoiceChip(
                    label: const Text('Expense'),
                    selected: _filterIndex == 1,
                    selectedColor: AppColors.expense.withValues(alpha: 0.20),
                    labelStyle: TextStyle(
                      color: _filterIndex == 1
                          ? AppColors.expense
                          : context.appColors.textSecondary,
                      fontWeight: _filterIndex == 1
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                    onSelected: (_) => setState(() => _filterIndex = 1),
                  ),
                  ChoiceChip(
                    label: const Text('Income'),
                    selected: _filterIndex == 2,
                    selectedColor: AppColors.mint.withValues(alpha: 0.25),
                    labelStyle: TextStyle(
                      color: _filterIndex == 2
                          ? context.appColors.incomeText
                          : context.appColors.textSecondary,
                      fontWeight: _filterIndex == 2
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                    onSelected: (_) => setState(() => _filterIndex = 2),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          Expanded(
            child: _viewIndex == 1
                ? const CalendarView()
                : asyncTx.when(
                    data: (items) {
                      final categoriesById = ref.watch(categoriesByIdProvider);
                      final filtered = filterTransactions(
                        transactions: items,
                        type: _typeFilter,
                        titleQuery: _searchController.text,
                        categoriesById: categoriesById,
                      );
                      final expense = sumByType(filtered, 'expense');
                      final income = sumByType(filtered, 'income');
                      final groups = groupTransactionsByDay(filtered);

                      if (filtered.isEmpty) {
                        final hasFilters =
                            _filterIndex != 0 ||
                            _searchController.text.trim().isNotEmpty;
                        return EmptyState(
                          title: 'No matching transactions',
                          message: 'Try another month, filter, or search term — or tap + to add one.',
                          icon: Icons.receipt_long_outlined,
                          action: hasFilters
                              ? OutlinedButton(
                                  onPressed: () {
                                    setState(() => _filterIndex = 0);
                                    _searchController.clear();
                                  },
                                  child: const Text('Clear filters'),
                                )
                              : null,
                        );
                      }

                      // Flatten groups into list items for lazy ListView.builder:
                      // Header (summary card) + Day Header or Transaction items.
                      final listItems = <_ListItem>[const _SummaryCardItem()];
                      for (final group in groups) {
                        listItems.add(_DayHeaderItem(group: group));
                        for (final tx in group.transactions) {
                          listItems.add(_TransactionRowItem(transaction: tx));
                        }
                      }

                      return ListView.builder(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          0,
                          AppSpacing.lg,
                          AppSpacing.xxxl,
                        ),
                        itemCount: listItems.length,
                        itemBuilder: (context, index) {
                          final item = listItems[index];
                          switch (item) {
                            case _SummaryCardItem():
                              return Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppSpacing.lg,
                                ),
                                child: AppCard(
                                  color: context.appColors.lavenderSurface,
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: _MonthStat(
                                          label: 'Income',
                                          value: income.format(),
                                          color: context.appColors.incomeText,
                                        ),
                                      ),
                                      Container(
                                        height: 36,
                                        width: 1,
                                        color: context.appColors.border,
                                      ),
                                      Expanded(
                                        child: _MonthStat(
                                          label: 'Expenses',
                                          value: expense.format(),
                                          color: AppColors.expense,
                                        ),
                                      ),
                                      Container(
                                        height: 36,
                                        width: 1,
                                        color: context.appColors.border,
                                      ),
                                      Expanded(
                                        child: _MonthStat(
                                          label: 'Net',
                                          value: Money.fromMinorUnits(
                                            income.minorUnits -
                                                expense.minorUnits,
                                          ).format(),
                                          color:
                                              (income.minorUnits >=
                                                  expense.minorUnits)
                                              ? context.appColors.incomeText
                                              : AppColors.expense,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            case _DayHeaderItem(:final group):
                              return Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppSpacing.sm,
                                  top: AppSpacing.sm,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        _dayLabel(group.day),
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall,
                                      ),
                                    ),
                                    Text(
                                      group.expenseTotal.isZero
                                          ? group.incomeTotal.format()
                                          : '-${group.expenseTotal.format()}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelMedium
                                          ?.copyWith(
                                            color: group.expenseTotal.isZero
                                                ? AppColors.mint
                                                : AppColors.expense,
                                          ),
                                    ),
                                  ],
                                ),
                              );
                            case _TransactionRowItem(:final transaction):
                              return Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppSpacing.sm,
                                ),
                                child: _TransactionTile(
                                  transaction: transaction,
                                ),
                              );
                          }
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

sealed class _ListItem {
  const _ListItem();
}

class _SummaryCardItem extends _ListItem {
  const _SummaryCardItem();
}

class _DayHeaderItem extends _ListItem {
  const _DayHeaderItem({required this.group});
  final TransactionDayGroup group;
}

class _TransactionRowItem extends _ListItem {
  const _TransactionRowItem({required this.transaction});
  final Transaction transaction;
}

class _MonthStat extends StatelessWidget {
  const _MonthStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: AppSpacing.xs),
        Text(
          value,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(color: color),
          textAlign: TextAlign.center,
        ),
      ],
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
    final when = DateFormat('h:mm a').format(transaction.occurredAt.toLocal());
    final categoriesById = ref.watch(categoriesByIdProvider);
    final cat = categoriesById[transaction.categoryId];
    final catName = cat?.name ?? 'Uncategorized';
    final hasTitle =
        transaction.title.trim().isNotEmpty && transaction.title.trim() != '—';
    final displayTitle = hasTitle ? transaction.title.trim() : catName;
    final displaySubtitle = hasTitle ? '$catName • $when' : when;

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
        color: context.appColors.card,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          onTap: () =>
              context.push('${AppRoutes.addTransaction}/${transaction.id}'),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
              border: Border.all(color: context.appColors.border),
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
                        displayTitle,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      Text(
                        displaySubtitle,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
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
