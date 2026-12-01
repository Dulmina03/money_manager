import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/theme_mode_provider.dart';
import '../../../shared/widgets/app_card.dart';
import '../../categories/data/category_providers.dart';
import '../../reminders/data/reminder_providers.dart';
import '../../transactions/data/transaction_providers.dart';
import '../data/export_providers.dart';
import '../data/json_backup_service.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  String _themeModeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
      case ThemeMode.system:
        return 'System default';
    }
  }

  IconData _themeModeIcon(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return Icons.light_mode_outlined;
      case ThemeMode.dark:
        return Icons.dark_mode_outlined;
      case ThemeMode.system:
        return Icons.brightness_auto_outlined;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          // Section: General & Notifications
          Text('Preferences', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Column(
              children: [
                _SettingsTile(
                  icon: _themeModeIcon(themeMode),
                  title: 'Theme',
                  subtitle: _themeModeLabel(themeMode),
                  onTap: () => _openThemePicker(context, ref, themeMode),
                ),
                const Divider(),
                _SettingsTile(
                  icon: Icons.notifications_outlined,
                  title: 'Notifications & Reminders',
                  subtitle: 'Permission status and scheduling help',
                  onTap: () => _openNotificationHelp(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          // Section: Data & Backup
          Text('Data & Backup', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Column(
              children: [
                _SettingsTile(
                  icon: Icons.table_chart_outlined,
                  title: 'Export Transactions (CSV)',
                  subtitle:
                      'Export spreadsheet of all expenses and income in LKR',
                  onTap: () => _exportCsv(context, ref),
                ),
                const Divider(),
                _SettingsTile(
                  icon: Icons.cloud_download_outlined,
                  title: 'Create Local Backup (JSON)',
                  subtitle: 'Export full database backup including budgets and reminders',
                  onTap: () => _exportJsonBackup(context, ref),
                ),
                const Divider(),
                _SettingsTile(
                  icon: Icons.restore_outlined,
                  title: 'Restore Backup (JSON)',
                  subtitle: 'Replace app data from a local JSON backup file',
                  onTap: () => _restoreJsonBackup(context, ref),
                ),
                const Divider(),
                _SettingsTile(
                  icon: Icons.upload_file,
                  title: 'Import Transactions',
                  subtitle: 'Import CSV or JSON transaction data',
                  onTap: () => context.go(AppRoutes.import),
                ),
                const Divider(),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          // Section: About
          Text('About', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Column(
              children: [
                _SettingsTile(
                  icon: Icons.info_outline,
                  title: AppConstants.appName,
                  subtitle: 'Version 1.0.0 (Offline-first & Privacy-first)',
                  onTap: () => _showAboutDialog(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Your financial data is stored locally on this device. Backups are never sent to external servers.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: context.appColors.textSecondary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xxl),
        ],
      ),
    );
  }

  Future<void> _exportCsv(BuildContext context, WidgetRef ref) async {
    try {
      final txList = await ref.read(allTransactionsProvider.future);
      final expenseCats = await ref.read(expenseCategoriesProvider.future);
      final incomeCats = await ref.read(incomeCategoriesProvider.future);

      final catsById = <int, Category>{};
      for (final c in [...expenseCats, ...incomeCats]) {
        catsById[c.id] = c;
      }

      final csvService = ref.read(csvExportServiceProvider);
      final csvString = csvService.generateCsv(
        transactions: txList,
        categoriesById: catsById,
      );

      final tempDir = await getTemporaryDirectory();
      final dateStr = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final file = File(
        '${tempDir.path}/money_manager_transactions_$dateStr.csv',
      );
      await file.writeAsString(csvString);

      final xFile = XFile(file.path, mimeType: 'text/csv');
      await SharePlus.instance.share(
        ShareParams(
          files: [xFile],
          subject: 'Money Manager Transactions (LKR)',
        ),
      );

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Exported ${txList.length} transactions (${AppConstants.defaultCurrencyCode}).',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not export CSV: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Future<void> _exportJsonBackup(BuildContext context, WidgetRef ref) async {
    try {
      final backupService = ref.read(jsonBackupServiceProvider);
      final jsonString = await backupService.createBackupJson();

      final tempDir = await getTemporaryDirectory();
      final dateStr = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final file = File('${tempDir.path}/money_manager_backup_$dateStr.json');
      await file.writeAsString(jsonString);

      final xFile = XFile(file.path, mimeType: 'application/json');
      await SharePlus.instance.share(
        ShareParams(files: [xFile], subject: 'Money Manager Backup (LKR)'),
      );

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Backup created successfully.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not create backup: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Future<void> _restoreJsonBackup(BuildContext context, WidgetRef ref) async {
    try {
      final pickedFiles = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );

      if (pickedFiles.isEmpty || pickedFiles.first.path == null) {
        return;
      }

      final file = File(pickedFiles.first.path!);
      final jsonString = await file.readAsString();

      final backupService = ref.read(jsonBackupServiceProvider);

      // Validate structure before showing confirmation dialog
      final validatedData = backupService.validateBackupJson(jsonString);
      final txCount = (validatedData['transactions'] as List).length;
      final catCount = (validatedData['categories'] as List).length;
      final budgetCount = (validatedData['budgets'] as List).length;
      final reminderCount = (validatedData['reminders'] as List).length;

      if (!context.mounted) return;

      final choice = await showDialog<RestoreMode>(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: const Text('Restore Backup'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Validated backup file containing:\n'
                  '• $txCount transactions (LKR)\n'
                  '• $catCount categories\n'
                  '• $budgetCount budgets\n'
                  '• $reminderCount reminders',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Choose restore mode:',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '• Replace: Wipes current data and replaces everything from backup.\n'
                  '• Merge: Keeps existing data and appends missing records (deduplicates by category and transaction key).',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              OutlinedButton(
                onPressed: () => Navigator.pop(context, RestoreMode.merge),
                child: const Text('Merge'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.error,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(context, RestoreMode.replace),
                child: const Text('Replace All'),
              ),
            ],
          );
        },
      );

      if (choice == null || !context.mounted) return;

      final restoreResult = await backupService.restoreBackup(
        jsonString,
        mode: choice,
      );

      // Resync reminders and invalidate state
      await ref.read(reminderActionsProvider).resyncAll();
      final now = DateTime.now();
      ref.invalidate(monthSummaryProvider((year: now.year, month: now.month)));
      ref.invalidate(allTransactionsProvider);
      ref.invalidate(expenseCategoriesProvider);
      ref.invalidate(incomeCategoriesProvider);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Restored ${restoreResult.transactionsRestored} transactions, '
              '${restoreResult.categoriesRestored} categories, '
              '${restoreResult.budgetsRestored} budgets, '
              '${restoreResult.remindersRestored} reminders.',
            ),
          ),
        );
      }
    } on BackupValidationException catch (e) {
      if (context.mounted) {
        showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Invalid Backup File'),
            content: Text(e.message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Restore failed: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  void _showAboutDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(AppConstants.appName),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppConstants.tagline,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'A personal money manager built for simplicity, privacy, and speed. '
              'All data is stored locally with SQLite and integer minor units in Sri Lankan Rupees (LKR).',
            ),
            const SizedBox(height: AppSpacing.md),
            const Text('Currency: LKR (Permanent)'),
            const Text('Storage: Offline SQLite (Drift)'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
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
              Row(
                children: [
                  Icon(
                    status.notificationsGranted
                        ? Icons.check_circle_outline
                        : Icons.cancel_outlined,
                    color: status.notificationsGranted
                        ? AppColors.mint
                        : AppColors.error,
                    size: 20,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      status.notificationsGranted ? 'Notifications: Allowed' : 'Notifications: Not allowed — reminders cannot appear.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Icon(
                    status.exactAlarmsAllowed
                        ? Icons.check_circle_outline
                        : Icons.info_outline,
                    color: status.exactAlarmsAllowed
                        ? AppColors.mint
                        : AppColors.warning,
                    size: 20,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      status.exactAlarmsAllowed ? 'Exact Alarms: Allowed' : 'Exact Alarms: Limited by Android battery saver. Reminders may deliver slightly delayed.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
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

  Future<void> _openThemePicker(
    BuildContext context,
    WidgetRef ref,
    ThemeMode currentMode,
  ) async {
    final selected = await showDialog<ThemeMode>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Choose theme'),
        children: [
          for (final mode in [
            ThemeMode.system,
            ThemeMode.light,
            ThemeMode.dark,
          ])
            ListTile(
              leading: Icon(
                _themeModeIcon(mode),
                color: mode == currentMode
                    ? dialogContext.appColors.primaryAccent
                    : dialogContext.appColors.textSecondary,
              ),
              title: Text(_themeModeLabel(mode)),
              trailing: mode == currentMode
                  ? Icon(
                      Icons.check_rounded,
                      color: dialogContext.appColors.primaryAccent,
                    )
                  : null,
              onTap: () => Navigator.of(dialogContext).pop(mode),
            ),
        ],
      ),
    );

    if (selected != null) {
      await ref.read(themeModeProvider.notifier).setThemeMode(selected);
    }
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: colors.lavenderSurface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: colors.primaryAccent, size: 22),
      ),
      title: Text(title, style: Theme.of(context).textTheme.titleSmall),
      subtitle: Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
      trailing: onTap != null
          ? Icon(Icons.chevron_right, color: colors.textSecondary)
          : null,
      onTap: onTap,
    );
  }
}
