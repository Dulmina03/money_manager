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
  bool _showArchived = false;

  Future<void> _showAddDialog(String kind) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => _CategoryNameDialog(
        title: kind == 'expense'
            ? 'Add expense category'
            : 'Add income category',
        onSubmit: (name) => ref
            .read(categoryRepositoryProvider)
            .create(
              name: name,
              kind: kind,
              iconName: 'label',
              colorValue: AppColors.primary.toARGB32(),
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kind = _kindIndex == 0 ? 'expense' : 'income';
    final asyncCategories = _showArchived
        ? ref.watch(categoriesByKindWithArchivedProvider(kind))
        : (kind == 'expense'
              ? ref.watch(expenseCategoriesProvider)
              : ref.watch(incomeCategoriesProvider));

    return Scaffold(
      appBar: AppBar(title: const Text('Categories')),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 0, label: Text('Expense')),
                      ButtonSegment(value: 1, label: Text('Income')),
                    ],
                    selected: {_kindIndex},
                    onSelectionChanged: (value) {
                      setState(() => _kindIndex = value.first);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerRight,
              child: FilterChip(
                label: const Text('Show archived'),
                selected: _showArchived,
                onSelected: (value) => setState(() => _showArchived = value),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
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
              onPressed: () => _showAddDialog(kind),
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

  Future<void> _showRenameDialog(BuildContext context, WidgetRef ref) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => _CategoryNameDialog(
        title: 'Rename category',
        initialName: category.name,
        onSubmit: (name) =>
            ref.read(categoryRepositoryProvider).rename(category.id, name),
      ),
    );
  }

  Future<void> _confirmArchive(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Archive category'),
        content: Text(
          'Archive "${category.name}"? Existing transactions keep this category, and you can restore it anytime.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Archive'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(categoryRepositoryProvider).archive(category.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = Color(category.colorValue);
    final subtitleParts = <String>[
      if (category.isDefault) 'Default',
      if (category.isArchived) 'Archived',
    ];

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xs,
      ),
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.18),
        child: Icon(_iconFor(category.iconName), color: color, size: 20),
      ),
      title: Text(
        category.name,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: category.isArchived ? context.appColors.textSecondary : null,
        ),
      ),
      subtitle: subtitleParts.isEmpty
          ? null
          : Text(
              subtitleParts.join(' • '),
              style: Theme.of(context).textTheme.bodySmall,
            ),
      trailing: PopupMenuButton<String>(
        tooltip: 'Category options',
        onSelected: (value) async {
          final repo = ref.read(categoryRepositoryProvider);
          if (value == 'rename') {
            await _showRenameDialog(context, ref);
          } else if (value == 'archive') {
            await _confirmArchive(context, ref);
          } else if (value == 'restore') {
            await repo.restore(category.id);
          }
        },
        itemBuilder: (context) => [
          const PopupMenuItem(value: 'rename', child: Text('Rename')),
          if (category.isArchived)
            const PopupMenuItem(value: 'restore', child: Text('Restore'))
          else
            const PopupMenuItem(value: 'archive', child: Text('Archive')),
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

class _CategoryNameDialog extends StatefulWidget {
  const _CategoryNameDialog({
    required this.title,
    required this.onSubmit,
    this.initialName = '',
  });

  final String title;
  final String initialName;
  final Future<void> Function(String name) onSubmit;

  @override
  State<_CategoryNameDialog> createState() => _CategoryNameDialogState();
}

class _CategoryNameDialogState extends State<_CategoryNameDialog> {
  late final TextEditingController _controller;
  String? _errorText;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final name = _controller.text.trim();
    if (name.isEmpty) {
      setState(() => _errorText = 'Enter a category name.');
      return;
    }
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    try {
      await widget.onSubmit(name);
      if (mounted) {
        Navigator.pop(context);
      }
    } on ArgumentError catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = e.message?.toString() ?? 'Invalid name.';
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        onChanged: (_) {
          if (_errorText != null) {
            setState(() => _errorText = null);
          }
        },
        decoration: InputDecoration(
          hintText: 'Category name',
          errorText: _errorText,
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
