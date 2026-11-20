import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/primary_button.dart';

class AddTransactionScreen extends StatefulWidget {
  const AddTransactionScreen({super.key});

  @override
  State<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends State<AddTransactionScreen> {
  int _typeIndex = 0; // 0 expense, 1 income

  @override
  Widget build(BuildContext context) {
    final isExpense = _typeIndex == 0;

    return Scaffold(
      appBar: AppBar(title: Text(isExpense ? 'Add Expense' : 'Add Income')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('Expense')),
              ButtonSegment(value: 1, label: Text('Income')),
            ],
            selected: {_typeIndex},
            onSelectionChanged: (value) {
              setState(() => _typeIndex = value.first);
            },
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Amount', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          const TextField(
            keyboardType: TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(prefixText: 'Rs. ', hintText: '0.00'),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Category', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          InputDecorator(
            decoration: const InputDecoration(
              suffixIcon: Icon(Icons.chevron_right),
            ),
            child: Text(
              'Select category',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Date', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          InputDecorator(
            decoration: const InputDecoration(
              suffixIcon: Icon(Icons.calendar_today_outlined),
            ),
            child: Text('Today', style: Theme.of(context).textTheme.bodyMedium),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Note (optional)',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          const TextField(
            maxLines: 3,
            decoration: InputDecoration(hintText: 'Add a note'),
          ),
          const SizedBox(height: AppSpacing.xxl),
          PrimaryButton(
            label: isExpense ? 'Save Expense' : 'Save Income',
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Saving will work after the database milestone.',
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
