import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/routing/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_card.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          AppCard(
            child: Column(
              children: [
                _MoreTile(
                  icon: Icons.alarm_outlined,
                  title: 'Reminders',
                  onTap: () => context.push(AppRoutes.reminders),
                ),
                const Divider(),
                _MoreTile(
                  icon: Icons.category_outlined,
                  title: 'Categories',
                  onTap: () => context.push(AppRoutes.categories),
                ),
                const Divider(),
                _MoreTile(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'Budgets',
                  onTap: () => context.push(AppRoutes.budgets),
                ),
                const Divider(),
                _MoreTile(
                  icon: Icons.settings_outlined,
                  title: 'Settings',
                  onTap: () => context.push(AppRoutes.settings),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MoreTile extends StatelessWidget {
  const _MoreTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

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
      trailing: Icon(Icons.chevron_right, color: colors.textSecondary),
      onTap: onTap,
    );
  }
}
