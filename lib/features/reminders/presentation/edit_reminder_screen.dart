import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../categories/data/category_providers.dart';
import '../data/reminder_providers.dart';
import '../domain/recurrence.dart';

class EditReminderScreen extends ConsumerStatefulWidget {
  const EditReminderScreen({super.key, this.reminderId});

  final int? reminderId;

  @override
  ConsumerState<EditReminderScreen> createState() => _EditReminderScreenState();
}

class _EditReminderScreenState extends ConsumerState<EditReminderScreen> {
  final _titleController = TextEditingController(text: 'Breakfast');
  final _messageController = TextEditingController(
    text: 'How much did you spend on breakfast?',
  );

  TimeOfDay _time = const TimeOfDay(hour: 9, minute: 0);
  RecurrenceType _type = RecurrenceType.daily;
  final Set<int> _weekdays = {1, 2, 3, 4, 5, 6, 7};
  int _dayOfMonth = 15;
  int _interval = 3;
  IntervalUnit _intervalUnit = IntervalUnit.days;
  Category? _category;
  DateTime _oneTimeAt = DateTime.now().add(const Duration(hours: 1));
  DateTime? _anchorAt;
  bool _loading = false;
  String? _error;

  bool get _isEditing => widget.reminderId != null;

  ReminderRecurrence get _recurrence {
    return ReminderRecurrence(
      type: _type,
      weekdays:
          _type == RecurrenceType.weekly ||
              (_type == RecurrenceType.custom && _weekdays.isNotEmpty)
          ? _weekdays.toList()
          : const [],
      dayOfMonth: _type == RecurrenceType.monthly ? _dayOfMonth : null,
      interval: _interval,
      intervalUnit: _intervalUnit,
      anchorAt: _anchorAt,
    );
  }

  ReminderRecurrence? get _recurrenceOrNull {
    try {
      return _recurrence;
    } on ArgumentError {
      return null;
    }
  }

  ReminderRecurrence? get _recurrenceForSchedule {
    final base = _recurrenceOrNull;
    if (base == null) return null;
    if (!base.usesIntervalAnchor) return base;
    if (base.anchorAt != null) return base;
    final anchor = const RecurrenceScheduler().initialAnchor(
      recurrence: base,
      hour: _time.hour,
      minute: _time.minute,
      after: DateTime.now(),
    );
    return base.copyWith(anchorAt: anchor);
  }

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      _loading = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final cats = await ref.read(expenseCategoriesProvider.future);
        if (cats.isNotEmpty && mounted) {
          setState(() => _category = cats.first);
        }
      });
    }
  }

  Future<void> _load() async {
    final reminder = await ref
        .read(reminderRepositoryProvider)
        .getById(widget.reminderId!);
    if (!mounted) return;
    if (reminder == null) {
      setState(() {
        _loading = false;
        _error = 'Reminder not found.';
      });
      return;
    }
    final recurrence = ReminderRecurrence.fromJson(reminder.recurrenceJson);
    final category = await ref
        .read(categoryRepositoryProvider)
        .getById(reminder.categoryId);
    if (!mounted) return;

    setState(() {
      _titleController.text = reminder.title;
      _messageController.text = reminder.message;
      _time = TimeOfDay(hour: reminder.hour, minute: reminder.minute);
      _type = recurrence.type;
      _weekdays
        ..clear()
        ..addAll(recurrence.weekdays);
      _dayOfMonth = recurrence.dayOfMonth ?? 15;
      _interval = recurrence.interval;
      _intervalUnit = recurrence.intervalUnit;
      _anchorAt = recurrence.anchorAt;
      _category = category;
      if (reminder.oneTimeAt != null) {
        _oneTimeAt = reminder.oneTimeAt!.toLocal();
      }
      _loading = false;
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null && mounted) setState(() => _time = picked);
  }

  Future<void> _save() async {
    if (_category == null) {
      setState(() => _error = 'Choose a category.');
      return;
    }
    if (_titleController.text.trim().isEmpty ||
        _messageController.text.trim().isEmpty) {
      setState(() => _error = 'Title and message are required.');
      return;
    }
    if ((_type == RecurrenceType.weekly ||
            (_type == RecurrenceType.custom &&
                _intervalUnit == IntervalUnit.weeks &&
                _weekdays.isEmpty)) &&
        _weekdays.isEmpty &&
        _type == RecurrenceType.weekly) {
      setState(() => _error = 'Select at least one weekday.');
      return;
    }

    final selectedWeekdays =
        _type == RecurrenceType.weekly ||
            (_type == RecurrenceType.custom && _weekdays.isNotEmpty)
        ? _weekdays.toList()
        : <int>[];
    final validation = ReminderRecurrence.validationError(
      type: _type,
      weekdays: selectedWeekdays,
      dayOfMonth: _type == RecurrenceType.monthly ? _dayOfMonth : null,
      interval: _interval,
    );
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }

    final recurrence = _recurrenceForSchedule;
    if (recurrence == null) {
      setState(() => _error = 'Invalid recurrence configuration.');
      return;
    }
    final actions = ref.read(reminderActionsProvider);
    final oneTime = _type == RecurrenceType.oneTime
        ? DateTime(
            _oneTimeAt.year,
            _oneTimeAt.month,
            _oneTimeAt.day,
            _time.hour,
            _time.minute,
          )
        : null;

    // Ask for notification permission when saving a reminder (non-blocking).
    await ref
        .read(reminderPermissionServiceProvider)
        .requestNotificationPermission();

    if (_isEditing) {
      await actions.update(
        id: widget.reminderId!,
        title: _titleController.text,
        message: _messageController.text,
        categoryId: _category!.id,
        hour: _time.hour,
        minute: _time.minute,
        recurrence: recurrence,
        oneTimeAt: oneTime,
        isEnabled: true,
      );
    } else {
      await actions.create(
        title: _titleController.text,
        message: _messageController.text,
        categoryId: _category!.id,
        hour: _time.hour,
        minute: _time.minute,
        recurrence: recurrence,
        oneTimeAt: oneTime,
      );
    }

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final schedule = _recurrenceForSchedule;
    DateTime? preview;
    if (schedule != null) {
      try {
        preview = const RecurrenceScheduler().nextOccurrence(
          recurrence: schedule,
          hour: _time.hour,
          minute: _time.minute,
          after: DateTime.now(),
          oneTimeAt: _type == RecurrenceType.oneTime
              ? DateTime(
                  _oneTimeAt.year,
                  _oneTimeAt.month,
                  _oneTimeAt.day,
                  _time.hour,
                  _time.minute,
                )
              : null,
        );
      } on ArgumentError {
        preview = null;
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Reminder' : 'Add Reminder'),
        actions: [
          if (_isEditing)
            IconButton(
              tooltip: 'Delete',
              onPressed: () async {
                await ref
                    .read(reminderActionsProvider)
                    .delete(widget.reminderId!);
                if (!context.mounted) return;
                Navigator.of(context).pop();
              },
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text('Reminder name', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          TextField(controller: _titleController),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Notification message',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(controller: _messageController, maxLines: 2),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: _pickTime,
                  child: InputDecorator(
                    decoration: const InputDecoration(labelText: 'Time'),
                    child: Text(_time.format(context)),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: InkWell(
                  onTap: () async {
                    final cats = await ref.read(
                      expenseCategoriesProvider.future,
                    );
                    if (!context.mounted) return;
                    final selected = await showModalBottomSheet<Category>(
                      context: context,
                      showDragHandle: true,
                      builder: (context) => ListView(
                        children: [
                          for (final c in cats)
                            ListTile(
                              title: Text(c.name),
                              onTap: () => Navigator.pop(context, c),
                            ),
                        ],
                      ),
                    );
                    if (selected != null) {
                      setState(() => _category = selected);
                    }
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(labelText: 'Category'),
                    child: Text(_category?.name ?? 'Select'),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Repeat', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final type in RecurrenceType.values)
                ChoiceChip(
                  label: Text(_typeLabel(type)),
                  selected: _type == type,
                  onSelected: (_) => setState(() {
                    _type = type;
                    // Changing recurrence type re-seeds custom interval anchors.
                    if (type != RecurrenceType.custom) {
                      _anchorAt = null;
                    }
                  }),
                ),
            ],
          ),
          if (_type == RecurrenceType.weekly ||
              _type == RecurrenceType.custom) ...[
            const SizedBox(height: AppSpacing.lg),
            Text('Weekdays', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                for (final day in [1, 2, 3, 4, 5, 6, 7])
                  FilterChip(
                    label: Text(
                      const [
                        'Mon',
                        'Tue',
                        'Wed',
                        'Thu',
                        'Fri',
                        'Sat',
                        'Sun',
                      ][day - 1],
                    ),
                    selected: _weekdays.contains(day),
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _weekdays.add(day);
                        } else {
                          _weekdays.remove(day);
                        }
                      });
                    },
                  ),
              ],
            ),
          ],
          if (_type == RecurrenceType.monthly) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Day of month: $_dayOfMonth',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Slider(
              value: _dayOfMonth.toDouble(),
              min: 1,
              max: 31,
              divisions: 30,
              label: '$_dayOfMonth',
              onChanged: (value) {
                setState(() => _dayOfMonth = value.round());
              },
            ),
          ],
          if (_type == RecurrenceType.custom) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Every $_interval ${_intervalUnit.name}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Slider(
              value: _interval.toDouble(),
              min: 1,
              max: 30,
              divisions: 29,
              label: '$_interval',
              onChanged: (value) => setState(() => _interval = value.round()),
            ),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                for (final unit in IntervalUnit.values)
                  ChoiceChip(
                    label: Text(unit.name),
                    selected: _intervalUnit == unit,
                    onSelected: (_) => setState(() => _intervalUnit = unit),
                  ),
              ],
            ),
          ],
          if (_type == RecurrenceType.oneTime) ...[
            const SizedBox(height: AppSpacing.lg),
            InkWell(
              onTap: () async {
                final date = await showDatePicker(
                  context: context,
                  initialDate: _oneTimeAt,
                  firstDate: DateTime.now().subtract(const Duration(days: 1)),
                  lastDate: DateTime(2100),
                );
                if (date != null) {
                  setState(() {
                    _oneTimeAt = DateTime(
                      date.year,
                      date.month,
                      date.day,
                      _time.hour,
                      _time.minute,
                    );
                  });
                }
              },
              child: InputDecorator(
                decoration: const InputDecoration(labelText: 'Date'),
                child: Text(DateFormat('MMM d, yyyy').format(_oneTimeAt)),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          AppCard(
            color: AppColors.lavender.withValues(alpha: 0.35),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Summary: ${schedule?.summary ?? 'Invalid schedule'}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  preview == null
                      ? 'No upcoming occurrence'
                      : 'Next: ${DateFormat('EEE, MMM d • h:mm a').format(preview)}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(_error!, style: const TextStyle(color: AppColors.error)),
          ],
          const SizedBox(height: AppSpacing.xxl),
          PrimaryButton(label: 'Save Reminder', onPressed: _save),
        ],
      ),
    );
  }

  String _typeLabel(RecurrenceType type) {
    return switch (type) {
      RecurrenceType.oneTime => 'One time',
      RecurrenceType.daily => 'Daily',
      RecurrenceType.weekly => 'Weekly',
      RecurrenceType.monthly => 'Monthly',
      RecurrenceType.custom => 'Custom',
    };
  }
}
