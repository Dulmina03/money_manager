import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utilities/money.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../categories/data/category_providers.dart';
import '../../transactions/data/transaction_providers.dart';
import '../../transactions/domain/transaction_grouping.dart';
import '../data/budget_providers.dart';
import '../domain/budget_progress.dart';

class BudgetsScreen extends ConsumerStatefulWidget {
  const BudgetsScreen({super.key});

  @override
  ConsumerState<BudgetsScreen> createState() => _BudgetsScreenState();
}

class _BudgetsScreenState extends ConsumerState<BudgetsScreen> {
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
  }

  void _shiftMonth(int delta) {
    setState(() => _month = DateTime(_month.year, _month.month + delta));
  }

  Future<void> _setBudget({int? categoryId, String? categoryName}) async {
    final controller = TextEditingController();
    final existing = categoryId == null
        ? await ref
              .read(budgetRepositoryProvider)
              .getMonthlyTotal(year: _month.year, month: _month.month)
        : await ref
              .read(budgetRepositoryProvider)
              .getCategoryBudget(
                year: _month.year,
                month: _month.month,
                categoryId: categoryId,
              );
    if (existing != null) {
      controller.text = Money.fromMinorUnits(existing.limitMinor)
          .format(showSymbol: false);
    }

    if (!mounted) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          categoryId == null
              ? 'Monthly budget'
              : 'Budget: ${categoryName ?? 'Category'}',
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            prefixText: 'Rs. ',
            hintText: '0.00',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true) {
      final money = Money.tryParse(controller.text);
      if (money == null || money.minorUnits <= 0) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Enter a valid budget amount.')),
          );
        }
      } else {
        await ref
            .read(budgetRepositoryProvider)
            .upsert(
              year: _month.year,
              month: _month.month,
              categoryId: categoryId,
              limit: money,
            );
      }
    }
    controller.dispose();
  }

  Color _barColor(BudgetStatus status) {
    return switch (status) {
      BudgetStatus.ok => AppColors.mint,
      BudgetStatus.warning => AppColors.warning,
      BudgetStatus.exceeded => AppColors.error,
    };
  }

  @override
  Widget build(BuildContext context) {
    final budgetsAsync = ref.watch(
      monthBudgetsProvider((year: _month.year, month: _month.month)),
    );
    final txAsync = ref.watch(
      monthTransactionsProvider((year: _month.year, month: _month.month)),
    );
    final categoriesAsync = ref.watch(expenseCategoriesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Budgets')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => _shiftMonth(-1),
                icon: const Icon(Icons.chevron_left),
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
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          budgetsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text(e.toString()),
            data: (budgets) {
              return txAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Text(e.toString()),
                data: (allMonthTx) {
                  final monthTx = filterTransactions(
                    transactions: allMonthTx,
                    type: 'expense',
                  );
                  final totalSpent = sumByType(monthTx, 'expense');
                  final monthly = budgets
                      .where((b) => b.categoryId == null)
                      .firstOrNull;
                  final categoryBudgets = budgets
                      .where((b) => b.categoryId != null)
                      .toList();
                  final categories =
                      categoriesAsync.value ?? const <Category>[];

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (monthly == null)
                        AppCard(
                          child: Text(
                            'No monthly budget set yet.',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: context.appColors.textSecondary,
                                ),
                          ),
                        )
                      else
                        _BudgetProgressCard(
                          title: 'Monthly total',
                          progress: BudgetProgress(
                            limit: Money.fromMinorUnits(monthly.limitMinor),
                            spent: totalSpent,
                          ),
                          barColor: _barColor,
                        ),
                      const SizedBox(height: AppSpacing.md),
                      PrimaryButton(
                        label: monthly == null
                            ? 'Set monthly budget'
                            : 'Edit monthly budget',
                        onPressed: () => _setBudget(),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      Text(
                        'Category budgets',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (categoryBudgets.isEmpty)
                        const EmptyState(
                          title: 'No category budgets',
                          message:
                              'Add a category budget to track spending limits.',
                          icon: Icons.account_balance_wallet_outlined,
                        )
                      else
                        for (final budget in categoryBudgets) ...[
                          Builder(
                            builder: (context) {
                              final cat = categories
                                  .where((c) => c.id == budget.categoryId)
                                  .firstOrNull;
                              final spentMinor = monthTx
                                  .where(
                                    (t) => t.categoryId == budget.categoryId,
                                  )
                                  .fold<int>(
                                    0,
                                    (sum, t) => sum + t.amountMinor,
                                  );
                              final progress = BudgetProgress(
                                limit: Money.fromMinorUnits(budget.limitMinor),
                                spent: Money.fromMinorUnits(spentMinor),
                              );
                              return Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppSpacing.md,
                                ),
                                child: _BudgetProgressCard(
                                  title: cat?.name ?? 'Category',
                                  progress: progress,
                                  barColor: _barColor,
                                  onEdit: () => _setBudget(
                                    categoryId: budget.categoryId,
                                    categoryName: cat?.name,
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      const SizedBox(height: AppSpacing.md),
                      PrimaryButton(
                        label: 'Add category budget',
                        backgroundColor: AppColors.mint,
                        foregroundColor: AppColors.textPrimary,
                        icon: Icons.add,
                        onPressed: () async {
                          final cats = categories;
                          if (cats.isEmpty) return;
                          final selected = await showModalBottomSheet<Category>(
                            context: context,
                            showDragHandle: true,
                            builder: (context) => ListView(
                              children: [
                                for (final c in cats)
                                  ListTile(
                                    title: Text(c.name),
                                    onTap: () => Navigator.pop(context, c),
                                  ),
                              ],
                            ),
                          );
                          if (selected != null) {
                            await _setBudget(
                              categoryId: selected.id,
                              categoryName: selected.name,
                            );
                          }
                        },
                      ),
                      const SizedBox(height: AppSpacing.xxxl),
                    ],
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

class _BudgetProgressCard extends StatelessWidget {
  const _BudgetProgressCard({
    required this.title,
    required this.progress,
    required this.barColor,
    this.onEdit,
  });

  final String title;
  final BudgetProgress progress;
  final Color Function(BudgetStatus) barColor;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final status = progress.status;
    final warningText = switch (status) {
      BudgetStatus.exceeded => 'Over budget',
      BudgetStatus.warning => 'Approaching limit',
      BudgetStatus.ok => null,
    };

    return AppCard(
      onTap: onEdit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              Text(
                '${progress.utilizationPercent.round()}%',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: barColor(status),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${progress.spent.format()} / ${progress.limit.format()}',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress.utilization.clamp(0.0, 1.0),
              minHeight: 8,
              backgroundColor: context.appColors.progressTrack,
              color: barColor(status),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            warningText ?? 'Remaining ${progress.remaining.format()}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: warningText == null
                  ? context.appColors.textSecondary
                  : barColor(status),
            ),
          ),
        ],
      ),
    );
  }
}
