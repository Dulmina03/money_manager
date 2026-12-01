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
import '../../../shared/widgets/primary_button.dart';
import '../../categories/data/category_providers.dart';
import '../../transactions/data/transaction_providers.dart';
import '../../transactions/domain/transaction_grouping.dart';
import '../domain/calendar_math.dart';

class CalendarView extends ConsumerStatefulWidget {
  const CalendarView({super.key});

  @override
  ConsumerState<CalendarView> createState() => _CalendarViewState();
}

class _CalendarViewState extends ConsumerState<CalendarView> {
  late DateTime _month;
  DateTime? _selectedDay;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _selectedDay = DateTime(now.year, now.month, now.day);
  }

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
      if (_selectedDay != null &&
          (_selectedDay!.year != _month.year ||
              _selectedDay!.month != _month.month)) {
        _selectedDay = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final asyncTx = ref.watch(
      monthTransactionsProvider((year: _month.year, month: _month.month)),
    );
    final categoriesById = ref.watch(categoriesByIdProvider);

    return asyncTx.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => EmptyState(
        title: 'Could not load calendar',
        message: error.toString(),
      ),
      data: (monthItems) {
        final byDay = <DateTime, List<Transaction>>{};
        for (final tx in monthItems) {
          final local = tx.occurredAt.toLocal();
          final day = DateTime(local.year, local.month, local.day);
          byDay.putIfAbsent(day, () => []).add(tx);
        }

        final selectedItems = _selectedDay == null
            ? const <Transaction>[]
            : (byDay[_selectedDay!] ?? const <Transaction>[]);
        final selectedExpense = sumByType(selectedItems, 'expense');
        final selectedIncome = sumByType(selectedItems, 'income');
        final grid = CalendarMath.monthGrid(_month);

        return ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.xxxl,
          ),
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
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: const [
                _WeekdayLabel('Mon'),
                _WeekdayLabel('Tue'),
                _WeekdayLabel('Wed'),
                _WeekdayLabel('Thu'),
                _WeekdayLabel('Fri'),
                _WeekdayLabel('Sat'),
                _WeekdayLabel('Sun'),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: grid.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 4,
                ),
                itemBuilder: (context, index) {
                  final day = grid[index];
                  if (day == null) {
                    return const SizedBox.shrink();
                  }
                  final dayTx = byDay[day] ?? const <Transaction>[];
                  final hasExpense = dayTx.any((t) => t.type == 'expense');
                  final hasIncome = dayTx.any((t) => t.type == 'income');
                  final selected =
                      _selectedDay != null &&
                      CalendarMath.isSameDay(day, _selectedDay!);
                  final isToday = CalendarMath.isSameDay(day, DateTime.now());

                  final semanticDay = DateFormat('MMMM d, yyyy').format(day);
                  final txCount = dayTx.length;
                  final semanticLabel = txCount == 0
                      ? '$semanticDay, no transactions'
                      : '$semanticDay, $txCount ${txCount == 1 ? 'transaction' : 'transactions'}';

                  return Semantics(
                    button: true,
                    selected: selected,
                    label: semanticLabel,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() => _selectedDay = day),
                      child: Container(
                        decoration: BoxDecoration(
                          color: selected
                              ? context.appColors.lavenderSurface
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected
                                ? context.appColors.primaryAccent
                                : (isToday
                                      ? AppColors.mint
                                      : Colors.transparent),
                            width: selected || isToday ? 1.5 : 1.0,
                          ),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '${day.day}',
                                style: TextStyle(
                                  fontWeight: selected || isToday
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: selected
                                      ? context.appColors.primaryAccent
                                      : (isToday
                                            ? context.appColors.incomeText
                                            : context.appColors.textPrimary),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (hasExpense && hasIncome) ...[
                                    const _Dot(color: AppColors.expense),
                                    const SizedBox(width: 3),
                                    const _Dot(color: AppColors.mint),
                                  ] else if (hasExpense)
                                    const _Dot(color: AppColors.expense)
                                  else if (hasIncome)
                                    const _Dot(color: AppColors.mint),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (_selectedDay == null)
              const EmptyState(
                title: 'Select a day',
                message: 'Tap a date to see that day’s transactions.',
                icon: Icons.calendar_today_outlined,
              )
            else ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      DateFormat('EEE, MMM d').format(_selectedDay!),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      final date = DateFormat('yyyy-MM-dd')
                          .format(_selectedDay!);
                      context.push(
                        '${AppRoutes.addTransaction}?type=expense&date=$date',
                      );
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('Add'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              AppCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Income ${selectedIncome.format()}',
                        style: const TextStyle(color: AppColors.mint),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'Expenses ${selectedExpense.format()}',
                        style: const TextStyle(color: AppColors.expense),
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (selectedItems.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
                  child: Text(
                    'No transactions on this day.',
                    textAlign: TextAlign.center,
                  ),
                )
              else
                for (final tx in selectedItems)
                  Builder(
                    builder: (context) {
                      final cat = categoriesById[tx.categoryId];
                      final catName = cat?.name ?? 'Uncategorized';
                      final hasTitle =
                          tx.title.trim().isNotEmpty && tx.title.trim() != '—';
                      final displayTitle = hasTitle ? tx.title.trim() : catName;
                      final displaySubtitle = hasTitle
                          ? '$catName • ${DateFormat('h:mm a').format(tx.occurredAt.toLocal())}'
                          : DateFormat('h:mm a')
                                .format(tx.occurredAt.toLocal());

                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: AppCard(
                          onTap: () => context.push(
                            '${AppRoutes.addTransaction}/${tx.id}',
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      displayTitle,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                    Text(
                                      displaySubtitle,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                '${tx.type == 'expense' ? '-' : '+'}'
                                '${Money.fromMinorUnits(tx.amountMinor).format()}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: tx.type == 'expense'
                                      ? AppColors.expense
                                      : AppColors.mint,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
              const SizedBox(height: AppSpacing.md),
              PrimaryButton(
                label: 'Add expense for this day',
                onPressed: () {
                  final date = DateFormat('yyyy-MM-dd').format(_selectedDay!);
                  context.push(
                    '${AppRoutes.addTransaction}?type=expense&date=$date',
                  );
                },
              ),
            ],
          ],
        );
      },
    );
  }
}

class _WeekdayLabel extends StatelessWidget {
  const _WeekdayLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.labelMedium,
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 5,
      height: 5,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
