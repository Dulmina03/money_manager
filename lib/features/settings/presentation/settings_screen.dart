import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_card.dart';
import '../../reminders/data/reminder_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          AppCard(
            child: Column(
              children: [
                _SettingsTile(
                  icon: Icons.notifications_outlined,
                  title: 'Notifications & Reminders',
                  subtitle: 'Permission help and reminder preferences',
                  onTap: () => _openNotificationHelp(context, ref),
                ),
                const Divider(),
                _SettingsTile(
                  icon: Icons.payments_outlined,
                  title: 'Currency',
                  subtitle: AppConstants.defaultCurrencyCode,
                  onTap: () {},
                ),
                const Divider(),
                _SettingsTile(
                  icon: Icons.upload_file_outlined,
                  title: 'Export Data',
                  subtitle: 'CSV / JSON',
                  onTap: () {},
                ),
                const Divider(),
                _SettingsTile(
                  icon: Icons.info_outline,
                  title: 'About',
                  subtitle: '${AppConstants.appName} v1.0.0',
                  onTap: () {},
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Your money data stays on this device by default.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Future<void> _openNotificationHelp(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final permissions = ref.read(reminderPermissionServiceProvider);
    final status = await permissions.currentStatus();
    if (!context.mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.xxl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Reminder permissions',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                status.notificationsGranted
                    ? 'Notifications: allowed'
                    : 'Notifications: not allowed — reminders cannot appear.',
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                status.exactAlarmsAllowed
                    ? 'Exact alarms: allowed'
                    : 'Exact alarms: limited — reminders may arrive a bit late '
                          '(Android battery rules). Manual expense entry still works.',
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: () async {
                  await permissions.requestNotificationPermission();
                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text('Request notification permission'),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton(
                onPressed: () => permissions.openNotificationSettings(),
                child: const Text('Open notification settings'),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton(
                onPressed: () => permissions.openExactAlarmSettings(),
                child: const Text('Open exact alarm settings'),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextButton(
                onPressed: () async {
                  await ref.read(reminderActionsProvider).resyncAll();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Reminders re-synced with Android alarms.',
                        ),
                      ),
                    );
                    Navigator.pop(context);
                  }
                },
                child: const Text('Re-sync reminder alarms'),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppColors.lavender.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: AppColors.primary, size: 22),
      ),
      title: Text(title, style: Theme.of(context).textTheme.titleSmall),
      subtitle: Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
      trailing: const Icon(Icons.chevron_right, color: AppColors.textSecondary),
      onTap: onTap,
    );
  }
}
