import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/section_header.dart';
import '../../calendar/domain/calendar_math.dart';
import '../../categories/data/category_providers.dart';
import '../../forecast/domain/month_end_forecast.dart';
import '../../transactions/data/transaction_providers.dart';
import '../domain/report_breakdown.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  late DateTime _month;
  int _tab = 0; // 0 expense, 1 income

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
  }

  void _shiftMonth(int delta) {
    setState(() => _month = DateTime(_month.year, _month.month + delta));
  }

  @override
  Widget build(BuildContext context) {
    final txAsync = ref.watch(
      monthTransactionsProvider((year: _month.year, month: _month.month)),
    );
    final expenseCats = ref.watch(expenseCategoriesProvider);
    final incomeCats = ref.watch(incomeCategoriesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: txAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => EmptyState(
          title: 'Could not load reports',
          message: error.toString(),
        ),
        data: (monthTx) {
          final categoriesById = <int, Category>{};
          for (final c in expenseCats.value ?? const <Category>[]) {
            categoriesById[c.id] = c;
          }
          for (final c in incomeCats.value ?? const <Category>[]) {
            categoriesById[c.id] = c;
          }
          // Include archived categories referenced by history.
          // (Active lists may omit them; names fall back to Unknown until loaded.)

          final summary = buildReportSummary(
            transactions: monthTx,
            categoriesById: categoriesById,
          );
          final breakdown = _tab == 0
              ? summary.expenseBreakdown
              : summary.incomeBreakdown;
          final now = DateTime.now();
          final forecast = MonthEndForecast.project(
            monthToDateExpense: summary.expense,
            asOf: (_month.year == now.year && _month.month == now.month)
                ? now
                : CalendarMath.monthEnd(_month),
            daysInMonth: CalendarMath.daysInMonth(_month),
          );

          return ListView(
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
              AppCard(
                color: AppColors.lavenderSurface,
                child: Row(
                  children: [
                    Expanded(
                      child: _CompareStat(
                        label: 'Income',
                        value: summary.income.format(),
                        color: const Color(0xFF0D9488),
                      ),
                    ),
                    Container(height: 36, width: 1, color: AppColors.border),
                    Expanded(
                      child: _CompareStat(
                        label: 'Expenses',
                        value: summary.expense.format(),
                        color: AppColors.expense,
                      ),
                    ),
                    Container(height: 36, width: 1, color: AppColors.border),
                    Expanded(
                      child: _CompareStat(
                        label: 'Net',
                        value: summary.net.format(),
                        color: (summary.net.minorUnits >= 0)
                            ? const Color(0xFF0D9488)
                            : AppColors.expense,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppCard(
                color: AppColors.mintSurface,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: AppColors.mint.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.auto_graph_rounded,
                            size: 16,
                            color: Color(0xFF0D9488),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          'Expected monthly total',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: const Color(0xFF0D9488),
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
                      'Estimate only — based on spending so far this month.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('Expenses')),
                  ButtonSegment(value: 1, label: Text('Income')),
                ],
                selected: {_tab},
                onSelectionChanged: (value) {
                  setState(() => _tab = value.first);
                },
              ),
              const SizedBox(height: AppSpacing.lg),
              if (breakdown.isEmpty)
                EmptyState(
                  title: _tab == 0 ? 'No expenses yet' : 'No income yet',
                  message: 'Add transactions to see category charts.',
                  icon: Icons.pie_chart_outline_rounded,
                )
              else ...[
                AppCard(
                  child: SizedBox(
                    height: 220,
                    child: PieChart(
                      PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 48,
                        sections: [
                          for (final item in breakdown)
                            PieChartSectionData(
                              color: Color(item.colorValue),
                              value: item.amount.minorUnits.toDouble(),
                              title: '${item.percent.round()}%',
                              radius: 56,
                              titleStyle: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                const SectionHeader(title: 'Category breakdown'),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var i = 0; i < breakdown.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        ListTile(
                          leading: CircleAvatar(
                            backgroundColor: Color(breakdown[i].colorValue)
                                .withValues(alpha: 0.2),
                            child: Icon(
                              Icons.circle,
                              size: 14,
                              color: Color(breakdown[i].colorValue),
                            ),
                          ),
                          title: Text(breakdown[i].categoryName),
                          subtitle: Text(
                            '${breakdown[i].percent.toStringAsFixed(1)}%',
                          ),
                          trailing: Text(
                            breakdown[i].amount.format(),
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xxxl),
            ],
          );
        },
      ),
    );
  }
}

class _CompareStat extends StatelessWidget {
  const _CompareStat({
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
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(color: color),
        ),
      ],
    );
  }
}
