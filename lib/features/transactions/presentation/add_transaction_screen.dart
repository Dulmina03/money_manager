import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utilities/money.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../categories/data/category_providers.dart';
import '../data/transaction_providers.dart';

class AddTransactionScreen extends ConsumerStatefulWidget {
  const AddTransactionScreen({
    super.key,
    this.transactionId,
    this.initialType = 'expense',
    this.initialDate,
  });

  final int? transactionId;
  final String initialType;
  final DateTime? initialDate;

  @override
  ConsumerState<AddTransactionScreen> createState() =>
      _AddTransactionScreenState();
}

class _AddTransactionScreenState extends ConsumerState<AddTransactionScreen> {
  final _amountController = TextEditingController();
  final _titleController = TextEditingController();
  final _noteController = TextEditingController();

  late int _typeIndex;
  Category? _category;
  late DateTime _occurredAt;
  bool _saving = false;
  bool _loadingExisting = false;
  String? _error;

  bool get _isEditing => widget.transactionId != null;
  bool get _isExpense => _typeIndex == 0;

  @override
  void initState() {
    super.initState();
    _typeIndex = widget.initialType == 'income' ? 1 : 0;
    final now = DateTime.now();
    if (widget.initialDate != null) {
      final d = widget.initialDate!;
      _occurredAt = DateTime(d.year, d.month, d.day, now.hour, now.minute);
    } else {
      _occurredAt = now;
    }
    if (_isEditing) {
      _loadingExisting = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadExisting());
    }
  }

  Future<void> _loadExisting() async {
    final repo = ref.read(transactionRepositoryProvider);
    final tx = await repo.getById(widget.transactionId!);
    if (tx == null || !mounted) {
      setState(() => _loadingExisting = false);
      return;
    }
    final category = await ref
        .read(categoryRepositoryProvider)
        .getById(tx.categoryId);
    setState(() {
      _typeIndex = tx.type == 'income' ? 1 : 0;
      _amountController.text = Money.fromMinorUnits(tx.amountMinor)
          .format(showSymbol: false);
      _titleController.text = tx.title;
      _noteController.text = tx.note ?? '';
      _occurredAt = tx.occurredAt.toLocal();
      _category = category;
      _loadingExisting = false;
    });
  }

  @override
  void dispose() {
    _amountController.dispose();
    _titleController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickCategory() async {
    final kind = _isExpense ? 'expense' : 'income';
    final repo = ref.read(categoryRepositoryProvider);
    // Fetch fresh categories each time to avoid stale data.
    List<Category> categories = [];
    String? errorMsg;
    try {
      categories = await repo.getByKind(kind);
    } catch (e) {
      errorMsg = e.toString();
    }
    if (!mounted) return;
    if (errorMsg != null) {
      await showDialog(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Error'),
          content: Text('Failed to load categories: $errorMsg'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }
    final selected = await showModalBottomSheet<Category>(
      context: context,
      showDragHandle: true,
      builder: (c) {
        if (categories.isEmpty) {
          return const Center(
            child: Text('No categories – add one in Settings'),
          );
        }
        return ListView.builder(
          itemCount: categories.length,
          itemBuilder: (c2, i) {
            final cat = categories[i];
            return ListTile(
              title: Text(cat.name),
              onTap: () => Navigator.pop(c, cat),
            );
          },
        );
      },
    );
    if (selected != null) {
      setState(() {
        _category = selected; // Do NOT auto‑populate title
      });
    }
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _occurredAt,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_occurredAt),
    );
    if (time == null) return;
    setState(() {
      _occurredAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _save() async {
    setState(() {
      _error = null;
      _saving = true;
    });
    final amount = Money.tryParse(_amountController.text);
    if (amount == null || amount.minorUnits <= 0) {
      setState(() {
        _error = 'Enter a valid amount greater than zero (max 2 decimals).';
        _saving = false;
      });
      return;
    }
    if (_category == null) {
      setState(() {
        _error = 'Please choose a category.';
        _saving = false;
      });
      return;
    }
    final title = _titleController.text.trim();
    try {
      final repo = ref.read(transactionRepositoryProvider);
      final type = _isExpense ? 'expense' : 'income';
      if (_isEditing) {
        await repo.update(
          id: widget.transactionId!,
          amount: amount,
          type: type,
          categoryId: _category!.id,
          title: title,
          note: _noteController.text,
          occurredAt: _occurredAt,
        );
      } else {
        await repo.create(
          amount: amount,
          type: type,
          categoryId: _category!.id,
          title: title,
          note: _noteController.text,
          occurredAt: _occurredAt,
        );
      }
      if (!mounted) return;
      final now = DateTime.now();
      ref.invalidate(monthSummaryProvider((year: now.year, month: now.month)));
      ref.invalidate(recentTransactionsProvider);
      ref.invalidate(allTransactionsProvider);
      context.pop();
    } catch (_) {
      setState(() {
        _error = 'Could not save. Please try again.';
        _saving = false;
      });
    }
  }

  Future<void> _confirmDelete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete transaction'),
        content: const Text(
          'Are you sure you want to delete this transaction? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      final repo = ref.read(transactionRepositoryProvider);
      await repo.delete(widget.transactionId!);
      if (!mounted) return;
      final now = DateTime.now();
      ref.invalidate(monthSummaryProvider((year: now.year, month: now.month)));
      ref.invalidate(recentTransactionsProvider);
      ref.invalidate(allTransactionsProvider);
      context.pop();
    } catch (_) {
      setState(() => _error = 'Could not delete. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingExisting) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final dateLabel = DateFormat('MMM d, yyyy • h:mm a').format(_occurredAt);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEditing
              ? (_isExpense ? 'Edit Expense' : 'Edit Income')
              : (_isExpense ? 'Add Expense' : 'Add Income'),
        ),
        actions: _isEditing
            ? [
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Delete transaction',
                  onPressed: _confirmDelete,
                ),
              ]
            : null,
      ),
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
              setState(() {
                _typeIndex = value.first;
                _category = null;
              });
            },
          ),
          const SizedBox(height: AppSpacing.xl),
          // Amount
          Text('Amount', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              prefixText: 'Rs. ',
              hintText: '0.00',
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          // Category
          Text('Category', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          InkWell(
            onTap: _pickCategory,
            borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
            child: InputDecorator(
              decoration: const InputDecoration(
                suffixIcon: Icon(Icons.chevron_right),
              ),
              child: Text(
                _category?.name ?? 'Select category',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: _category == null
                      ? context.appColors.textSecondary
                      : context.appColors.textPrimary,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          // Title (optional)
          Text('Title', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _titleController,
            decoration: const InputDecoration(hintText: 'e.g. Breakfast'),
          ),
          const SizedBox(height: AppSpacing.lg),
          // Note (optional)
          Text(
            'Note (optional)',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _noteController,
            maxLines: 3,
            decoration: const InputDecoration(hintText: 'Add a note'),
          ),
          const SizedBox(height: AppSpacing.lg),
          // Date & time
          Text('Date & time', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          InkWell(
            onTap: _pickDateTime,
            borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
            child: InputDecorator(
              decoration: const InputDecoration(
                suffixIcon: Icon(Icons.calendar_today_outlined),
              ),
              child: Text(
                dateLabel,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(
              _error!,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: AppColors.error),
            ),
          ],
          PrimaryButton(
            label: _saving
                ? 'Saving…'
                : (_isExpense ? 'Save Expense' : 'Save Income'),
            onPressed: _saving ? null : _save,
          ),
        ],
      ),
    );
  }
}
