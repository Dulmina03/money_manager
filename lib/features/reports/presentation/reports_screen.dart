import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/empty_state.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: const EmptyState(
        title: 'Reports coming soon',
        message: 'Charts and category breakdowns will use your real transaction data.',
        icon: Icons.pie_chart_outline_rounded,
      ),
    );
  }
}
