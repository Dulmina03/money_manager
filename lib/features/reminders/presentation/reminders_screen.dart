import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/primary_button.dart';

class RemindersScreen extends StatelessWidget {
  const RemindersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reminders')),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: [
            const Expanded(
              child: EmptyState(
                title: 'Reminders coming soon',
                message:
                    'Create one-time, daily, weekly, monthly or custom reminders. '
                    'Reply with an amount straight from the notification.',
                icon: Icons.alarm_outlined,
              ),
            ),
            PrimaryButton(
              label: 'Add Reminder',
              icon: Icons.add_alert_outlined,
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Reminder scheduling arrives in a later milestone.',
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
