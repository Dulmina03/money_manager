import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/primary_button.dart';
import '../data/category_providers.dart';

class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key});

  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen> {
  int _kindIndex = 0; // 0 expense, 1 income

  @override
  Widget build(BuildContext context) {
    final kind = _kindIndex == 0 ? 'expense' : 'income';
    final asyncCategories = kind == 'expense'
        ? ref.watch(expenseCategoriesProvider)
        : ref.watch(incomeCategoriesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Categories')),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: [
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Expense')),
                ButtonSegment(value: 1, label: Text('Income')),
              ],
              selected: {_kindIndex},
              onSelectionChanged: (value) {
                setState(() => _kindIndex = value.first);
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            Expanded(
              child: asyncCategories.when(
                data: (items) {
                  if (items.isEmpty) {
                    return const EmptyState(
                      title: 'No categories',
                      message: 'Add a category to organise your transactions.',
                      icon: Icons.category_outlined,
                    );
                  }
                  return AppCard(
                    padding: EdgeInsets.zero,
                    child: ListView.separated(
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final category = items[index];
                        return _CategoryTile(category: category);
                      },
                    ),
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => EmptyState(
                  title: 'Could not load categories',
                  message: error.toString(),
                  icon: Icons.error_outline,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: 'Add Category',
              backgroundColor: AppColors.mint,
              foregroundColor: AppColors.textPrimary,
              icon: Icons.add,
              onPressed: () async {
                final nameController = TextEditingController();
                final saved = await showDialog<bool>(
                  context: context,
                  builder: (context) {
                    return AlertDialog(
                      title: Text(
                        _kindIndex == 0
                            ? 'Add expense category'
                            : 'Add income category',
                      ),
                      content: TextField(
                        controller: nameController,
                        autofocus: true,
                        decoration: const InputDecoration(
                          hintText: 'Category name',
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Save'),
                        ),
                      ],
                    );
                  },
                );

                if (saved == true && nameController.text.trim().isNotEmpty) {
                  await ref
                      .read(categoryRepositoryProvider)
                      .create(
                        name: nameController.text,
                        kind: kind,
                        iconName: 'label',
                        colorValue: AppColors.primary.toARGB32(),
                      );
                }
                nameController.dispose();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryTile extends ConsumerWidget {
  const _CategoryTile({required this.category});

  final Category category;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = Color(category.colorValue);

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xs,
      ),
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.18),
        child: Icon(_iconFor(category.iconName), color: color, size: 20),
      ),
      title: Text(category.name, style: Theme.of(context).textTheme.titleSmall),
      subtitle: category.isDefault
          ? Text('Default', style: Theme.of(context).textTheme.bodySmall)
          : null,
      trailing: PopupMenuButton<String>(
        onSelected: (value) async {
          final repo = ref.read(categoryRepositoryProvider);
          if (value == 'rename') {
            final controller = TextEditingController(text: category.name);
            final ok = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Rename category'),
                content: TextField(controller: controller, autofocus: true),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Save'),
                  ),
                ],
              ),
            );
            if (ok == true && controller.text.trim().isNotEmpty) {
              await repo.rename(category.id, controller.text);
            }
            controller.dispose();
          } else if (value == 'archive') {
            await repo.archive(category.id);
          }
        },
        itemBuilder: (context) => const [
          PopupMenuItem(value: 'rename', child: Text('Rename')),
          PopupMenuItem(value: 'archive', child: Text('Archive')),
        ],
      ),
    );
  }

  IconData _iconFor(String name) {
    return switch (name) {
      'restaurant' => Icons.restaurant,
      'directions_car' => Icons.directions_car,
      'shopping_bag' => Icons.shopping_bag,
      'receipt_long' => Icons.receipt_long,
      'local_grocery_store' => Icons.local_grocery_store,
      'favorite' => Icons.favorite,
      'school' => Icons.school,
      'payments' => Icons.payments,
      'work' => Icons.work,
      'card_giftcard' => Icons.card_giftcard,
      'label' => Icons.label_outline,
      _ => Icons.more_horiz,
    };
  }
}
