import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/recurrence.dart';

class ReminderRepository {
  ReminderRepository(this._db);

  final AppDatabase _db;
  final _scheduler = const RecurrenceScheduler();

  Stream<List<Reminder>> watchAll() {
    return (_db.select(_db.reminders)..orderBy([
          (t) => OrderingTerm.asc(t.hour),
          (t) => OrderingTerm.asc(t.minute),
          (t) => OrderingTerm.asc(t.id),
        ]))
        .watch();
  }

  Future<Reminder?> getById(int id) {
    return (_db.select(
      _db.reminders,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  /// Ensures custom every-N schedules have a stable [ReminderRecurrence.anchorAt].
  ReminderRecurrence _ensureAnchor({
    required ReminderRecurrence recurrence,
    required int hour,
    required int minute,
    DateTime? existingAnchor,
  }) {
    if (!recurrence.usesIntervalAnchor) {
      return recurrence.copyWith(clearAnchorAt: true);
    }

    final anchor =
        existingAnchor ??
        recurrence.anchorAt ??
        _scheduler.initialAnchor(
          recurrence: recurrence,
          hour: hour,
          minute: minute,
          after: DateTime.now(),
        );

    return recurrence.copyWith(anchorAt: anchor);
  }

  void _validateInputs({
    required String title,
    required String message,
    required int hour,
    required int minute,
    int? snoozeMinutes,
  }) {
    if (title.trim().isEmpty) {
      throw ArgumentError('Reminder title cannot be empty');
    }
    if (message.trim().isEmpty) {
      throw ArgumentError('Reminder message cannot be empty');
    }
    if (hour < 0 || hour > 23) {
      throw ArgumentError('Hour must be between 0 and 23');
    }
    if (minute < 0 || minute > 59) {
      throw ArgumentError('Minute must be between 0 and 59');
    }
    if (snoozeMinutes != null && snoozeMinutes <= 0) {
      throw ArgumentError('Snooze minutes must be positive');
    }
  }

  Future<int> create({
    required String title,
    required String message,
    required int categoryId,
    required int hour,
    required int minute,
    required ReminderRecurrence recurrence,
    DateTime? oneTimeAt,
    bool isEnabled = true,
    int? snoozeMinutes,
  }) async {
    _validateInputs(
      title: title,
      message: message,
      hour: hour,
      minute: minute,
      snoozeMinutes: snoozeMinutes,
    );
    final resolved = _ensureAnchor(
      recurrence: recurrence,
      hour: hour,
      minute: minute,
    );
    final now = DateTime.now().toUtc();
    final next = isEnabled
        ? _scheduler.nextOccurrence(
            recurrence: resolved,
            hour: hour,
            minute: minute,
            after: DateTime.now(),
            oneTimeAt: oneTimeAt,
          )
        : null;

    return _db
        .into(_db.reminders)
        .insert(
          RemindersCompanion.insert(
            title: title.trim(),
            message: message.trim(),
            categoryId: categoryId,
            hour: hour,
            minute: minute,
            recurrenceType: resolved.type.name,
            recurrenceJson: Value(resolved.toJson()),
            isEnabled: Value(isEnabled),
            snoozeMinutes: Value(snoozeMinutes),
            oneTimeAt: Value(oneTimeAt?.toUtc()),
            nextScheduledAt: Value(next?.toUtc()),
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  Future<void> update({
    required int id,
    required String title,
    required String message,
    required int categoryId,
    required int hour,
    required int minute,
    required ReminderRecurrence recurrence,
    DateTime? oneTimeAt,
    required bool isEnabled,
    int? snoozeMinutes,
  }) async {
    _validateInputs(
      title: title,
      message: message,
      hour: hour,
      minute: minute,
      snoozeMinutes: snoozeMinutes,
    );
    final existing = await getById(id);
    if (existing == null) {
      throw StateError('Reminder not found');
    }
    final previous = ReminderRecurrence.fromJson(existing.recurrenceJson);

    // Keep prior anchor when the interval schedule is unchanged; otherwise re-seed.
    final keepAnchor =
        previous.usesIntervalAnchor &&
        recurrence.usesIntervalAnchor &&
        previous.interval == recurrence.interval &&
        previous.intervalUnit == recurrence.intervalUnit &&
        previous.anchorAt != null;

    final resolved = _ensureAnchor(
      recurrence: recurrence,
      hour: hour,
      minute: minute,
      existingAnchor: keepAnchor ? previous.anchorAt : null,
    );

    final next = isEnabled
        ? _scheduler.nextOccurrence(
            recurrence: resolved,
            hour: hour,
            minute: minute,
            after: DateTime.now(),
            oneTimeAt: oneTimeAt,
          )
        : null;

    await (_db.update(_db.reminders)..where((t) => t.id.equals(id))).write(
      RemindersCompanion(
        title: Value(title.trim()),
        message: Value(message.trim()),
        categoryId: Value(categoryId),
        hour: Value(hour),
        minute: Value(minute),
        recurrenceType: Value(resolved.type.name),
        recurrenceJson: Value(resolved.toJson()),
        isEnabled: Value(isEnabled),
        snoozeMinutes: Value(snoozeMinutes),
        oneTimeAt: Value(oneTimeAt?.toUtc()),
        nextScheduledAt: Value(next?.toUtc()),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<void> setEnabled(int id, bool enabled) async {
    final reminder = await getById(id);
    if (reminder == null) return;

    var recurrence = ReminderRecurrence.fromJson(reminder.recurrenceJson);
    if (recurrence.usesIntervalAnchor && recurrence.anchorAt == null) {
      recurrence = _ensureAnchor(
        recurrence: recurrence,
        hour: reminder.hour,
        minute: reminder.minute,
      );
    }

    final next = enabled
        ? _scheduler.nextOccurrence(
            recurrence: recurrence,
            hour: reminder.hour,
            minute: reminder.minute,
            after: DateTime.now(),
            oneTimeAt: reminder.oneTimeAt,
          )
        : null;

    await (_db.update(_db.reminders)..where((t) => t.id.equals(id))).write(
      RemindersCompanion(
        isEnabled: Value(enabled),
        recurrenceJson: Value(recurrence.toJson()),
        nextScheduledAt: Value(next?.toUtc()),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<void> delete(int id) async {
    await (_db.delete(_db.reminders)..where((t) => t.id.equals(id))).go();
  }

  Future<void> updateNextScheduledAt(int id, DateTime? next) async {
    await (_db.update(_db.reminders)..where((t) => t.id.equals(id))).write(
      RemindersCompanion(
        nextScheduledAt: Value(next?.toUtc()),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<void> markTriggered({
    required int id,
    required DateTime triggeredAt,
    DateTime? nextScheduledAt,
  }) async {
    await (_db.update(_db.reminders)..where((t) => t.id.equals(id))).write(
      RemindersCompanion(
        lastTriggeredAt: Value(triggeredAt.toUtc()),
        nextScheduledAt: Value(nextScheduledAt?.toUtc()),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }
}
