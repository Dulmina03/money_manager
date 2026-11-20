import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/empty_state.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  int _viewIndex = 0; // 0 list, 1 calendar
  int _filterIndex = 0; // 0 all, 1 expense, 2 income

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Transactions')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Row(
              children: [
                Expanded(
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
              ],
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
            child: _viewIndex == 0
                ? const EmptyState(
                    title: 'No transactions yet',
                    message:
                        'Your expenses and income will show here in a list.',
                    icon: Icons.receipt_long_outlined,
                  )
                : const EmptyState(
                    title: 'Calendar ready',
                    message: 'Month markers and day totals will appear once you add transactions.',
                    icon: Icons.calendar_today_outlined,
                  ),
          ),
        ],
      ),
    );
  }
}
