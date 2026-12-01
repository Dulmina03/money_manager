import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utilities/money.dart';
import '../../../core/utilities/startup_tracker.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/section_header.dart';
import '../../calendar/domain/calendar_math.dart';
import '../../categories/data/category_providers.dart';
import '../../forecast/domain/month_end_forecast.dart';
import '../../transactions/data/transaction_providers.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      StartupTracker.mark('DASHBOARD_USABLE');
    });

    final now = DateTime.now();
    final monthLabel = DateFormat('MMM yyyy').format(now);
    final summaryAsync = ref.watch(
      monthSummaryProvider((year: now.year, month: now.month)),
    );
    final recentAsync = ref.watch(recentTransactionsProvider);
    final categoriesById = ref.watch(categoriesByIdProvider);

    if (summaryAsync.hasValue && recentAsync.hasValue) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        StartupTracker.mark('DASHBOARD_DATA_READY');
      });
    }

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(
              monthSummaryProvider((year: now.year, month: now.month)),
            );
            ref.invalidate(recentTransactionsProvider);
            await ref
                .read(
                  monthSummaryProvider((year: now.year, month: now.month))
                      .future,
                )
                .catchError(
                  (_) => MonthSummary(
                    income: Money.fromMinorUnits(0),
                    expense: Money.fromMinorUnits(0),
                  ),
                );
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.lg,
                    AppSpacing.lg,
                    AppSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppConstants.appName,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            Text(
                              monthLabel,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => context.push(AppRoutes.reminders),
                        icon: const Icon(Icons.notifications_none_rounded),
                        tooltip: 'Reminders',
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    summaryAsync.when(
                      data: (summary) => Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _SummaryTile(
                                  label: 'Income',
                                  value: summary.income.format(),
                                  color: AppColors.mint,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: _SummaryTile(
                                  label: 'Expenses',
                                  value: summary.expense.format(),
                                  color: AppColors.expense,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          AppCard(
                            color: context.appColors.card,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Remaining',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelMedium
                                          ?.copyWith(
                                            color:
                                                context.appColors.textSecondary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.sm,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: summary.balance.isNegative
                                            ? context.appColors.roseSurface
                                            : context.appColors.mintSurface,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: summary.balance.isNegative
                                              ? AppColors.expense.withValues(
                                                  alpha: 0.3,
                                                )
                                              : AppColors.mint.withValues(
                                                  alpha: 0.3,
                                                ),
                                        ),
                                      ),
                                      child: Text(
                                        summary.balance.isNegative
                                            ? 'Deficit'
                                            : 'On Track',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: summary.balance.isNegative
                                              ? AppColors.expense
                                              : context.appColors.incomeText,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  summary.balance.format(),
                                  style: Theme.of(context)
                                      .textTheme
                                      .displaySmall
                                      ?.copyWith(
                                        color: summary.balance.isNegative
                                            ? AppColors.expense
                                            : context.appColors.textPrimary,
                                      ),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Text(
                                  summary.expense.isZero &&
                                          summary.income.isZero
                                      ? 'Add income and expenses to see your monthly balance.'
                                      : 'Balance = income − expenses for $monthLabel.',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          _ForecastCard(expense: summary.expense, asOf: now),
                        ],
                      ),
                      loading: () => Column(
                        children: [
                          const Row(
                            children: [
                              Expanded(
                                child: _SummaryTile(
                                  label: 'Income',
                                  value: '—',
                                  color: AppColors.mint,
                                ),
                              ),
                              SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: _SummaryTile(
                                  label: 'Expenses',
                                  value: '—',
                                  color: AppColors.expense,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          AppCard(
                            color: context.appColors.card,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Remaining',
                                  style: Theme.of(context).textTheme.labelMedium
                                      ?.copyWith(
                                        color: context.appColors.textSecondary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  '—',
                                  style: Theme.of(context)
                                      .textTheme
                                      .displaySmall,
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Text(
                                  'Loading summary for $monthLabel...',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      error: (error, _) => AppCard(
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Could not load totals.',
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(color: AppColors.error),
                              ),
                            ),
                            TextButton(
                              onPressed: () => ref.invalidate(
                                monthSummaryProvider((
                                  year: now.year,
                                  month: now.month,
                                )),
                              ),
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    const SectionHeader(title: 'Quick actions'),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _QuickAction(
                          icon: Icons.remove_circle_outline,
                          label: 'Add Expense',
                          color: AppColors.primary,
                          onTap: () => context.push(
                            '${AppRoutes.addTransaction}?type=expense',
                          ),
                        ),
                        _QuickAction(
                          icon: Icons.add_circle_outline,
                          label: 'Add Income',
                          color: AppColors.mint,
                          onTap: () => context.push(
                            '${AppRoutes.addTransaction}?type=income',
                          ),
                        ),
                        _QuickAction(
                          icon: Icons.alarm_add_outlined,
                          label: 'Reminder',
                          color: AppColors.lavender,
                          onTap: () => context.push(AppRoutes.reminders),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    SectionHeader(
                      title: 'Recent transactions',
                      actionLabel: 'See all',
                      onAction: () => context.go(AppRoutes.transactions),
                    ),
                    recentAsync.when(
                      data: (items) {
                        if (items.isEmpty) {
                          return AppCard(
                            child: Text(
                              'No transactions yet. Tap + to add your first expense or income.',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    color: context.appColors.textSecondary,
                                  ),
                            ),
                          );
                        }
                        return AppCard(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              for (var i = 0; i < items.length; i++) ...[
                                if (i > 0) const Divider(height: 1),
                                Builder(
                                  builder: (context) {
                                    final tx = items[i];
                                    final cat = categoriesById[tx.categoryId];
                                    final catName =
                                        cat?.name ?? 'Uncategorized';
                                    final hasCustomTitle =
                                        tx.title.trim().isNotEmpty &&
                                        tx.title.trim() != '—' &&
                                        tx.title.trim() != catName;
                                    final isExpense = tx.type == 'expense';

                                    return ListTile(
                                      onTap: () => context.push(
                                        '${AppRoutes.addTransaction}/${tx.id}',
                                      ),
                                      leading: CircleAvatar(
                                        radius: 18,
                                        backgroundColor:
                                            (isExpense
                                                    ? AppColors.expense
                                                    : AppColors.mint)
                                                .withValues(alpha: 0.18),
                                        child: Icon(
                                          isExpense
                                              ? Icons.arrow_upward_rounded
                                              : Icons.arrow_downward_rounded,
                                          color: isExpense
                                              ? AppColors.expense
                                              : context.appColors.incomeText,
                                          size: 18,
                                        ),
                                      ),
                                      title: Text(
                                        catName,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      subtitle: Text(
                                        hasCustomTitle
                                            ? '${tx.title.trim()} • ${DateFormat('MMM d • h:mm a').format(tx.occurredAt.toLocal())}'
                                            : DateFormat(
                                                'MMM d • h:mm a',
                                              ).format(tx.occurredAt.toLocal()),
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      trailing: Text(
                                        '${isExpense ? '-' : '+'}'
                                        '${Money.fromMinorUnits(tx.amountMinor).format()}',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: isExpense
                                              ? AppColors.expense
                                              : AppColors.mint,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                      loading: () => const Center(
                        child: Padding(
                          padding: EdgeInsets.all(AppSpacing.lg),
                          child: CircularProgressIndicator(),
                        ),
                      ),
                      error: (error, _) => AppCard(
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Could not load recent transactions.',
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(color: AppColors.error),
                              ),
                            ),
                            TextButton(
                              onPressed: () =>
                                  ref.invalidate(recentTransactionsProvider),
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxxl),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ForecastCard extends StatelessWidget {
  const _ForecastCard({required this.expense, required this.asOf});

  final Money expense;
  final DateTime asOf;

  @override
  Widget build(BuildContext context) {
    final forecast = MonthEndForecast.project(
      monthToDateExpense: expense,
      asOf: asOf,
      daysInMonth: CalendarMath.daysInMonth(asOf),
    );

    return AppCard(
      color: context.appColors.lavenderSurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.lavender.withValues(
                    alpha: Theme.of(context).brightness == Brightness.dark
                        ? 0.22
                        : 0.8,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.trending_up_rounded,
                  size: 16,
                  color: context.appColors.primaryAccent,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'Month-end estimate',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: context.appColors.primaryAccent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            forecast?.estimatedMonthEndExpense.format() ?? '—',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            forecast == null
                ? 'Estimate unavailable.'
                : 'Estimated from spending so far '
                      '(day ${forecast.elapsedDays} of ${forecast.daysInMonth}). '
                      'This is an estimate, not a guarantee.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isIncome = color == AppColors.mint;
    final colors = context.appColors;
    return AppCard(
      color: isIncome ? colors.mintSurface : colors.roseSurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: isIncome
                      ? AppColors.mint.withValues(alpha: 0.35)
                      : AppColors.expense.withValues(alpha: 0.25),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isIncome
                      ? Icons.arrow_downward_rounded
                      : Icons.arrow_upward_rounded,
                  size: 15,
                  color: isIncome ? colors.incomeText : AppColors.expense,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            value,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: isIncome ? colors.incomeText : AppColors.expense,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isMint = color == AppColors.mint;
    final isLavender = color == AppColors.lavender;
    final bgColor = isMint
        ? AppColors.mint.withValues(alpha: 0.22)
        : isLavender
        ? AppColors.lavender.withValues(alpha: 0.35)
        : AppColors.lavender.withValues(alpha: 0.25);
    final iconColor = isMint
        ? context.appColors.incomeText
        : context.appColors.primaryAccent;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
              child: Icon(icon, color: iconColor),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(label, style: Theme.of(context).textTheme.labelMedium),
          ],
        ),
      ),
    );
  }
}
