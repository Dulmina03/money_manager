import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/database/app_database.dart';
import 'package:money_manager/features/categories/data/category_repository.dart';
import 'package:money_manager/features/reminders/data/reminder_repository.dart';
import 'package:money_manager/features/reminders/domain/recurrence.dart';

void main() {
  late AppDatabase db;
  late ReminderRepository repo;
  late int categoryId;

  setUp(() async {
    db = AppDatabase.memory();
    repo = ReminderRepository(db);
    categoryId = (await CategoryRepository(db).getByKind('expense')).first.id;
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'create rejects empty title/message, out-of-range time, and invalid snooze',
    () async {
      final rec = ReminderRecurrence(type: RecurrenceType.daily);

      expect(
        () => repo.create(
          title: '   ',
          message: 'Check',
          categoryId: categoryId,
          hour: 9,
          minute: 0,
          recurrence: rec,
        ),
        throwsArgumentError,
      );
      expect(
        () => repo.create(
          title: 'Breakfast',
          message: ' ',
          categoryId: categoryId,
          hour: 9,
          minute: 0,
          recurrence: rec,
        ),
        throwsArgumentError,
      );
      expect(
        () => repo.create(
          title: 'Breakfast',
          message: 'Check',
          categoryId: categoryId,
          hour: 24,
          minute: 0,
          recurrence: rec,
        ),
        throwsArgumentError,
      );
      expect(
        () => repo.create(
          title: 'Breakfast',
          message: 'Check',
          categoryId: categoryId,
          hour: 9,
          minute: 60,
          recurrence: rec,
        ),
        throwsArgumentError,
      );
      expect(
        () => repo.create(
          title: 'Breakfast',
          message: 'Check',
          categoryId: categoryId,
          hour: 9,
          minute: 0,
          recurrence: rec,
          snoozeMinutes: 0,
        ),
        throwsArgumentError,
      );
    },
  );

  test('update throws StateError for missing reminder and preserves interval anchor', () async {
    final customRec = ReminderRecurrence(
      type: RecurrenceType.custom,
      interval: 3,
      intervalUnit: IntervalUnit.days,
    );

    expect(
      () => repo.update(
        id: 99999,
        title: 'Missing',
        message: 'Check',
        categoryId: categoryId,
        hour: 9,
        minute: 0,
        recurrence: customRec,
        isEnabled: true,
      ),
      throwsStateError,
    );

    final id = await repo.create(
      title: 'Water bill',
      message: 'Pay water bill',
      categoryId: categoryId,
      hour: 10,
      minute: 30,
      recurrence: customRec,
    );
    final created = await repo.getById(id);
    final createdRec = ReminderRecurrence.fromJson(created!.recurrenceJson);
    expect(createdRec.anchorAt, isNotNull);

    await repo.update(
      id: id,
      title: 'Water bill updated',
      message: 'Pay water bill',
      categoryId: categoryId,
      hour: 11,
      minute: 0,
      recurrence: customRec,
      isEnabled: true,
    );
    final updated = await repo.getById(id);
    final updatedRec = ReminderRecurrence.fromJson(updated!.recurrenceJson);
    expect(updated.title, 'Water bill updated');
    expect(updatedRec.anchorAt, createdRec.anchorAt);
  });
}
