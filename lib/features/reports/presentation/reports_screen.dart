import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/section_header.dart';
import '../../calendar/domain/calendar_math.dart';
import '../../forecast/domain/month_end_forecast.dart';
import '../data/report_providers.dart';
import '../domain/report_breakdown.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  late DateTime _month;
  int _tab = 0; // 0 expense, 1 income
  int? _touchedIndex;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
  }

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
      _touchedIndex = null;
    });
  }

  Color _sliceLabelColor(Color sliceColor) {
    return ThemeData.estimateBrightnessForColor(sliceColor) == Brightness.dark
        ? AppColors.onPrimary
        : AppColors.textPrimary;
  }

  PieChartSectionData _buildPieSection({
    required CategorySpend item,
    required bool isTouched,
    required AppThemeColors colors,
  }) {
    final sliceColor = Color(item.colorValue);
    return PieChartSectionData(
      color: sliceColor,
      value: item.amount.minorUnits.toDouble(),
      showTitle: item.percent >= 5 || isTouched,
      title: '${item.percent.round()}%',
      radius: isTouched ? 60 : 52,
      borderSide: isTouched
          ? BorderSide(color: colors.textPrimary, width: 2)
          : BorderSide(color: colors.card, width: 1.5),
      titleStyle: TextStyle(
        fontSize: isTouched ? 13 : 11,
        fontWeight: FontWeight.w700,
        color: _sliceLabelColor(sliceColor),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reportAsync = ref.watch(
      monthlyReportSummaryProvider((year: _month.year, month: _month.month)),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: reportAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              EmptyState(
                title: 'Could not load reports',
                message: error.toString(),
              ),
              OutlinedButton(
                onPressed: () => ref.invalidate(
                  monthlyReportSummaryProvider((
                    year: _month.year,
                    month: _month.month,
                  )),
                ),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (summary) {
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
                    tooltip: 'Previous month',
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
                    tooltip: 'Next month',
                    onPressed: () => _shiftMonth(1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              AppCard(
                color: context.appColors.lavenderSurface,
                child: Row(
                  children: [
                    Expanded(
                      child: _CompareStat(
                        label: 'Income',
                        value: summary.income.format(),
                        color: context.appColors.incomeText,
                      ),
                    ),
                    Container(
                      height: 36,
                      width: 1,
                      color: context.appColors.border,
                    ),
                    Expanded(
                      child: _CompareStat(
                        label: 'Expenses',
                        value: summary.expense.format(),
                        color: AppColors.expense,
                      ),
                    ),
                    Container(
                      height: 36,
                      width: 1,
                      color: context.appColors.border,
                    ),
                    Expanded(
                      child: _CompareStat(
                        label: 'Net',
                        value: summary.net.format(),
                        color: (summary.net.minorUnits >= 0)
                            ? context.appColors.incomeText
                            : AppColors.expense,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppCard(
                color: context.appColors.mintSurface,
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
                          child: Icon(
                            Icons.auto_graph_rounded,
                            size: 16,
                            color: context.appColors.incomeText,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          'Expected monthly total',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: context.appColors.incomeText,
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
                  setState(() {
                    _tab = value.first;
                    _touchedIndex = null;
                  });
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
                Builder(
                  builder: (context) {
                    final colors = context.appColors;
                    final selectedIdx =
                        (_touchedIndex != null &&
                            _touchedIndex! >= 0 &&
                            _touchedIndex! < breakdown.length)
                        ? _touchedIndex
                        : null;
                    final selectedItem = selectedIdx != null
                        ? breakdown[selectedIdx]
                        : null;
                    final tabTotal = _tab == 0
                        ? summary.expense
                        : summary.income;

                    return AppCard(
                      child: SizedBox(
                        height: 220,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            PieChart(
                              PieChartData(
                                sectionsSpace: 2,
                                centerSpaceRadius: 50,
                                pieTouchData: PieTouchData(
                                  touchCallback: (event, response) {
                                    if (event is! FlTapUpEvent ||
                                        response == null ||
                                        response.touchedSection == null) {
                                      return;
                                    }
                                    final idx = response
                                        .touchedSection!
                                        .touchedSectionIndex;
                                    setState(() {
                                      if (idx < 0 || idx >= breakdown.length) {
                                        _touchedIndex = null;
                                      } else {
                                        _touchedIndex = (_touchedIndex == idx)
                                            ? null
                                            : idx;
                                      }
                                    });
                                  },
                                ),
                                sections: [
                                  for (var i = 0; i < breakdown.length; i++)
                                    _buildPieSection(
                                      item: breakdown[i],
                                      isTouched: i == selectedIdx,
                                      colors: colors,
                                    ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: 96,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    selectedItem?.categoryName ??
                                        (_tab == 0 ? 'Expenses' : 'Income'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(color: colors.textSecondary),
                                  ),
                                  const SizedBox(height: 2),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      (selectedItem?.amount ?? tabTotal)
                                          .format(),
                                      textAlign: TextAlign.center,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            color: colors.textPrimary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                  if (selectedItem != null)
                                    Text(
                                      '${selectedItem.percent.toStringAsFixed(1)}%',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color: colors.primaryAccent,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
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
                          selected: i == _touchedIndex,
                          selectedTileColor: context.appColors.lavenderSurface,
                          onTap: () {
                            setState(() {
                              _touchedIndex = (_touchedIndex == i) ? null : i;
                            });
                          },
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
