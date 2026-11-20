import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/empty_state.dart';

class BudgetsScreen extends StatelessWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Budgets')),
      body: const EmptyState(
        title: 'Budgets coming soon',
        message: 'Set monthly and category budgets. Progress and warnings will appear here.',
        icon: Icons.account_balance_wallet_outlined,
      ),
    );
  }
}
