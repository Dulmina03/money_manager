import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/primary_button.dart';
import '../data/reminder_providers.dart';
import '../domain/recurrence.dart';
import 'edit_reminder_screen.dart';

class RemindersScreen extends ConsumerWidget {
  const RemindersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncReminders = ref.watch(remindersProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Reminders')),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: [
            Expanded(
              child: asyncReminders.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => EmptyState(
                  title: 'Could not load reminders',
                  message: e.toString(),
                ),
                data: (items) {
                  if (items.isEmpty) {
                    return const EmptyState(
                      title: 'No reminders yet',
                      message: 'Create a Breakfast reminder to practice logging expenses on time.',
                      icon: Icons.alarm_outlined,
                    );
                  }
                  return ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      return _ReminderTile(reminder: items[index]);
                    },
                  );
                },
              ),
            ),
            PrimaryButton(
              label: 'Add Reminder',
              icon: Icons.add_alert_outlined,
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const EditReminderScreen(),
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

class _ReminderTile extends ConsumerWidget {
  const _ReminderTile({required this.reminder});

  final Reminder reminder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recurrence = ReminderRecurrence.fromJson(reminder.recurrenceJson);
    final time = DateFormat('h:mm a')
        .format(DateTime(2025, 1, 1, reminder.hour, reminder.minute));
    final next = reminder.nextScheduledAt?.toLocal();

    return AppCard(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => EditReminderScreen(reminderId: reminder.id),
          ),
        );
      },
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: reminder.isEnabled
                  ? AppColors.mint.withValues(alpha: 0.18)
                  : context.appColors.lavenderSurface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.alarm_rounded,
              color: reminder.isEnabled
                  ? context.appColors.incomeText
                  : context.appColors.textSecondary,
              size: 20,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reminder.title,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  '$time · ${recurrence.summary}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (next != null)
                  Text(
                    'Next: ${DateFormat('MMM d, h:mm a').format(next)}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
          ),
          Switch(
            value: reminder.isEnabled,
            onChanged: (value) {
              ref.read(reminderActionsProvider).setEnabled(reminder.id, value);
            },
          ),
        ],
      ),
    );
  }
}
