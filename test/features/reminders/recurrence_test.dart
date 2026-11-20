import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/features/reminders/domain/recurrence.dart';

void main() {
  const scheduler = RecurrenceScheduler();

  group('validation', () {
    test('rejects weekdays outside 1–7', () {
      expect(
        () => ReminderRecurrence(type: RecurrenceType.weekly, weekdays: [0, 1]),
        throwsArgumentError,
      );
      expect(
        () => ReminderRecurrence(type: RecurrenceType.weekly, weekdays: [1, 8]),
        throwsArgumentError,
      );
    });

    test('rejects weekly without weekdays', () {
      expect(
        () => ReminderRecurrence(type: RecurrenceType.weekly),
        throwsArgumentError,
      );
    });

    test('rejects monthly day outside 1–31', () {
      expect(
        () => ReminderRecurrence(type: RecurrenceType.monthly, dayOfMonth: 0),
        throwsArgumentError,
      );
      expect(
        () => ReminderRecurrence(type: RecurrenceType.monthly, dayOfMonth: 32),
        throwsArgumentError,
      );
      expect(
        () => ReminderRecurrence(type: RecurrenceType.monthly),
        throwsArgumentError,
      );
    });

    test('rejects interval less than 1', () {
      expect(
        () => ReminderRecurrence(type: RecurrenceType.custom, interval: 0),
        throwsArgumentError,
      );
    });

    test(
      'scheduler refuses invalid configs instead of silent wrong schedules',
      () {
        final invalidWeekly = ReminderRecurrence.fromJson(
          '{"type":"weekly","weekdays":[]}',
        );
        // fromJson sanitizes empty weekly → daily fallback
        expect(invalidWeekly.type, RecurrenceType.daily);

        expect(
          () => scheduler.nextOccurrence(
            recurrence: ReminderRecurrence(
              type: RecurrenceType.custom,
              interval: 3,
              intervalUnit: IntervalUnit.days,
            ),
            hour: 9,
            minute: 0,
            after: DateTime(2025, 1, 1, 8),
          ),
          throwsArgumentError,
        );
      },
    );
  });

  group('oneTime', () {
    test('fires once and then stops', () {
      final at = DateTime(2025, 1, 20, 9);
      final recurrence = ReminderRecurrence(type: RecurrenceType.oneTime);

      expect(
        scheduler.nextOccurrence(
          recurrence: recurrence,
          hour: 9,
          minute: 0,
          after: DateTime(2025, 1, 19, 8),
          oneTimeAt: at,
        ),
        at,
      );
      expect(
        scheduler.nextOccurrence(
          recurrence: recurrence,
          hour: 9,
          minute: 0,
          after: at,
          oneTimeAt: at,
        ),
        isNull,
      );
    });
  });

  group('daily', () {
    test('advances to next calendar day after time passes', () {
      final next = scheduler.nextOccurrence(
        recurrence: ReminderRecurrence(type: RecurrenceType.daily),
        hour: 9,
        minute: 0,
        after: DateTime(2025, 1, 20, 9, 0),
      );
      expect(next, DateTime(2025, 1, 21, 9));
    });

    test('preserves local wall-clock across month boundary', () {
      final next = scheduler.nextOccurrence(
        recurrence: ReminderRecurrence(type: RecurrenceType.daily),
        hour: 9,
        minute: 30,
        after: DateTime(2025, 1, 31, 9, 30),
      );
      expect(next, DateTime(2025, 2, 1, 9, 30));
    });

    test('preserves local wall-clock across year boundary', () {
      final next = scheduler.nextOccurrence(
        recurrence: ReminderRecurrence(type: RecurrenceType.daily),
        hour: 8,
        minute: 0,
        after: DateTime(2025, 12, 31, 8, 0),
      );
      expect(next, DateTime(2026, 1, 1, 8));
    });
  });

  group('weekly', () {
    test('fires only on selected weekdays', () {
      // 2025-01-20 is Monday.
      final next = scheduler.nextOccurrence(
        recurrence: ReminderRecurrence(
          type: RecurrenceType.weekly,
          weekdays: const [1, 5],
        ),
        hour: 9,
        minute: 0,
        after: DateTime(2025, 1, 20, 10),
      );
      expect(next, DateTime(2025, 1, 24, 9)); // Friday
    });

    test('supports multiple weekdays in order', () {
      final recurrence = ReminderRecurrence(
        type: RecurrenceType.weekly,
        weekdays: const [2, 4, 6],
      );
      var cursor = DateTime(2025, 1, 20, 8); // Monday morning
      final hits = <DateTime>[];
      for (var i = 0; i < 3; i++) {
        final next = scheduler.nextOccurrence(
          recurrence: recurrence,
          hour: 7,
          minute: 0,
          after: cursor,
        )!;
        hits.add(next);
        cursor = next;
      }
      expect(hits.map((d) => d.weekday).toList(), [2, 4, 6]);
      expect(hits.every((d) => d.hour == 7 && d.minute == 0), isTrue);
    });
  });

  group('monthly', () {
    test('day 31 skips February and lands on March 31', () {
      final next = scheduler.nextOccurrence(
        recurrence: ReminderRecurrence(
          type: RecurrenceType.monthly,
          dayOfMonth: 31,
        ),
        hour: 9,
        minute: 0,
        after: DateTime(2025, 1, 31, 9),
      );
      expect(next, DateTime(2025, 3, 31, 9));
    });

    test('day 31 skips April (30 days) to May 31', () {
      final next = scheduler.nextOccurrence(
        recurrence: ReminderRecurrence(
          type: RecurrenceType.monthly,
          dayOfMonth: 31,
        ),
        hour: 9,
        minute: 0,
        after: DateTime(2025, 3, 31, 9),
      );
      expect(next, DateTime(2025, 5, 31, 9));
    });

    test('day 29 works in leap-year February', () {
      final next = scheduler.nextOccurrence(
        recurrence: ReminderRecurrence(
          type: RecurrenceType.monthly,
          dayOfMonth: 29,
        ),
        hour: 8,
        minute: 0,
        after: DateTime(2024, 1, 30, 8),
      );
      expect(next, DateTime(2024, 2, 29, 8));
    });

    test('day 29 skips non-leap February', () {
      final next = scheduler.nextOccurrence(
        recurrence: ReminderRecurrence(
          type: RecurrenceType.monthly,
          dayOfMonth: 29,
        ),
        hour: 8,
        minute: 0,
        after: DateTime(2025, 1, 29, 8),
      );
      expect(next, DateTime(2025, 3, 29, 8));
    });

    test('February 28 non-leap stays on the 28th', () {
      final next = scheduler.nextOccurrence(
        recurrence: ReminderRecurrence(
          type: RecurrenceType.monthly,
          dayOfMonth: 28,
        ),
        hour: 10,
        minute: 0,
        after: DateTime(2025, 1, 28, 10),
      );
      expect(next, DateTime(2025, 2, 28, 10));
    });
  });

  group('custom intervals with anchoring', () {
    test('every 3 days stays on the same phase across calls', () {
      final anchor = DateTime(2025, 1, 1, 9);
      final recurrence = ReminderRecurrence(
        type: RecurrenceType.custom,
        interval: 3,
        intervalUnit: IntervalUnit.days,
        anchorAt: anchor,
      );

      final first = scheduler.nextOccurrence(
        recurrence: recurrence,
        hour: 9,
        minute: 0,
        after: DateTime(2025, 1, 1, 8),
      );
      expect(first, DateTime(2025, 1, 1, 9));

      final second = scheduler.nextOccurrence(
        recurrence: recurrence,
        hour: 9,
        minute: 0,
        after: first!,
      );
      expect(second, DateTime(2025, 1, 4, 9));

      // Calling from an arbitrary time between occurrences must not drift.
      final between = scheduler.nextOccurrence(
        recurrence: recurrence,
        hour: 9,
        minute: 0,
        after: DateTime(2025, 1, 2, 12),
      );
      expect(between, DateTime(2025, 1, 4, 9));

      final third = scheduler.nextOccurrence(
        recurrence: recurrence,
        hour: 9,
        minute: 0,
        after: DateTime(2025, 1, 5, 0),
      );
      expect(third, DateTime(2025, 1, 7, 9));
    });

    test('every 2 weeks stays anchored', () {
      final recurrence = ReminderRecurrence(
        type: RecurrenceType.custom,
        interval: 2,
        intervalUnit: IntervalUnit.weeks,
        anchorAt: DateTime(2025, 1, 6, 8), // Monday
      );

      final first = scheduler.nextOccurrence(
        recurrence: recurrence,
        hour: 8,
        minute: 0,
        after: DateTime(2025, 1, 6, 7),
      );
      expect(first, DateTime(2025, 1, 6, 8));

      final second = scheduler.nextOccurrence(
        recurrence: recurrence,
        hour: 8,
        minute: 0,
        after: first!,
      );
      expect(second, DateTime(2025, 1, 20, 8));
    });

    test(
      'custom monthly from Jan 31 skips February instead of overflowing',
      () {
        final recurrence = ReminderRecurrence(
          type: RecurrenceType.custom,
          interval: 1,
          intervalUnit: IntervalUnit.months,
          anchorAt: DateTime(2025, 1, 31, 9),
        );

        final afterJan = scheduler.nextOccurrence(
          recurrence: recurrence,
          hour: 9,
          minute: 0,
          after: DateTime(2025, 1, 31, 9),
        );
        // Must NOT become early March via DateTime overflow.
        expect(afterJan, DateTime(2025, 3, 31, 9));
      },
    );

    test('custom every 2 months from Jan 31 skips invalid months', () {
      final recurrence = ReminderRecurrence(
        type: RecurrenceType.custom,
        interval: 2,
        intervalUnit: IntervalUnit.months,
        anchorAt: DateTime(2025, 1, 31, 9),
      );

      final next = scheduler.nextOccurrence(
        recurrence: recurrence,
        hour: 9,
        minute: 0,
        after: DateTime(2025, 1, 31, 9),
      );
      // Jan + 2 months = March (has 31).
      expect(next, DateTime(2025, 3, 31, 9));

      final afterMarch = scheduler.nextOccurrence(
        recurrence: recurrence,
        hour: 9,
        minute: 0,
        after: next!,
      );
      // March + 2 = May 31.
      expect(afterMarch, DateTime(2025, 5, 31, 9));
    });

    test('custom weekday selection behaves like weekly', () {
      final next = scheduler.nextOccurrence(
        recurrence: ReminderRecurrence(
          type: RecurrenceType.custom,
          weekdays: const [1, 5],
        ),
        hour: 9,
        minute: 0,
        after: DateTime(2025, 1, 20, 10),
      );
      expect(next, DateTime(2025, 1, 24, 9));
    });
  });

  group('JSON deserialization', () {
    test('handles empty and malformed payloads', () {
      expect(ReminderRecurrence.fromJson('').type, RecurrenceType.daily);
      expect(ReminderRecurrence.fromJson('{}').type, RecurrenceType.daily);
      expect(
        ReminderRecurrence.fromJson('not-json').type,
        RecurrenceType.daily,
      );
      expect(ReminderRecurrence.fromJson('[]').type, RecurrenceType.daily);
    });

    test('handles unknown type and unit safely', () {
      final parsed = ReminderRecurrence.fromJson(
        '{"type":"yearly","intervalUnit":"fortnight","weekdays":[1]}',
      );
      expect(parsed.type, RecurrenceType.daily);
    });

    test('filters invalid weekdays and clamps interval', () {
      final parsed = ReminderRecurrence.fromJson(
        '{"type":"weekly","weekdays":[1,0,7,99],"interval":-3}',
      );
      expect(parsed.type, RecurrenceType.weekly);
      expect(parsed.weekdays, [1, 7]);
      expect(parsed.interval, 1);
    });

    test('round-trips valid config including anchor', () {
      final original = ReminderRecurrence(
        type: RecurrenceType.custom,
        interval: 5,
        intervalUnit: IntervalUnit.days,
        anchorAt: DateTime(2025, 6, 1, 7, 30),
      );
      final restored = ReminderRecurrence.fromJson(original.toJson());
      expect(restored.type, original.type);
      expect(restored.interval, 5);
      expect(restored.intervalUnit, IntervalUnit.days);
      expect(restored.anchorAt, original.anchorAt);
    });

    test('preserves monthly day when valid', () {
      final restored = ReminderRecurrence.fromJson(
        '{"type":"monthly","dayOfMonth":15}',
      );
      expect(restored.type, RecurrenceType.monthly);
      expect(restored.dayOfMonth, 15);
    });
  });

  group('summaries', () {
    test('readable summaries for all types', () {
      expect(
        ReminderRecurrence(type: RecurrenceType.oneTime).summary,
        'One time',
      );
      expect(
        ReminderRecurrence(type: RecurrenceType.daily).summary,
        'Every day',
      );
      expect(
        ReminderRecurrence(
          type: RecurrenceType.weekly,
          weekdays: const [1, 5],
        ).summary,
        'Every Monday and Friday',
      );
      expect(
        ReminderRecurrence(
          type: RecurrenceType.monthly,
          dayOfMonth: 15,
        ).summary,
        'Monthly on the 15th',
      );
      expect(
        ReminderRecurrence(
          type: RecurrenceType.custom,
          interval: 3,
          intervalUnit: IntervalUnit.days,
          anchorAt: DateTime(2025, 1, 1),
        ).summary,
        'Every 3 days',
      );
    });
  });

  group('local time / DST-safe calendar math', () {
    test('daily uses calendar date construction not 24h duration', () {
      // Constructed local times must keep hour/minute even when day length ≠ 24h.
      final before = DateTime(2025, 3, 9, 1, 30); // near common US DST spring
      final next = scheduler.nextOccurrence(
        recurrence: ReminderRecurrence(type: RecurrenceType.daily),
        hour: 1,
        minute: 30,
        after: before,
      );
      expect(next!.hour, 1);
      expect(next.minute, 30);
      expect(next.day, before.day + 1);
    });

    test('weekly preserves configured local time', () {
      final next = scheduler.nextOccurrence(
        recurrence: ReminderRecurrence(
          type: RecurrenceType.weekly,
          weekdays: const [3],
        ),
        hour: 22,
        minute: 15,
        after: DateTime(2025, 1, 20, 23), // Monday night → next Wed
      );
      expect(next, DateTime(2025, 1, 22, 22, 15));
    });
  });

  group('Milestone 13 — Reliability: Overdue & Timezone Recurrence Recovery', () {
    test('overdue recurring daily reminder advances to upcoming slot', () {
      // Alarm was set for 09:00 AM on Jan 10, but phone was off until Jan 12 at 11:30 AM
      final now = DateTime(2025, 1, 12, 11, 30);
      final next = scheduler.nextOccurrence(
        recurrence: ReminderRecurrence(type: RecurrenceType.daily),
        hour: 9,
        minute: 0,
        after: now,
      );
      // Since 09:00 has already passed today (Jan 12 11:30), next must be Jan 13 09:00
      expect(next, DateTime(2025, 1, 13, 9, 0));
    });

    test('overdue recurring weekly reminder advances to next valid weekday in future', () {
      // Reminder scheduled for Mondays & Thursdays at 8:00 AM.
      // Phone offline through Mon Jan 6. It turns on Wed Jan 8 at 14:00.
      final now = DateTime(2025, 1, 8, 14, 0); // Wednesday
      final next = scheduler.nextOccurrence(
        recurrence: ReminderRecurrence(
          type: RecurrenceType.weekly,
          weekdays: const [1, 4], // Mon=1, Thu=4
        ),
        hour: 8,
        minute: 0,
        after: now,
      );
      // Next occurrence must be Thursday Jan 9 at 8:00 AM
      expect(next, DateTime(2025, 1, 9, 8, 0));
    });

    test(
      'overdue monthly day 31 skips invalid months when advancing from past',
      () {
        // Anchored on Jan 31 at 10:00 AM.
        // Current time is Feb 15 at 12:00.
        // February has no 31st, so it must skip Feb and schedule for Mar 31 at 10:00 AM.
        final now = DateTime(2025, 2, 15, 12, 0);
        final next = scheduler.nextOccurrence(
          recurrence: ReminderRecurrence(
            type: RecurrenceType.monthly,
            dayOfMonth: 31,
          ),
          hour: 10,
          minute: 0,
          after: now,
        );
        expect(next, DateTime(2025, 3, 31, 10, 0));
      },
    );

    test('timezone shift preserving local wall-clock time across offsets', () {
      // User creates reminder for 08:30 AM local time.
      // When timezone changes (e.g. traveling), the date construction DateTime(y, m, d, h, m)
      // in the new timezone maintains 08:30 local wall-clock.
      final localNow = DateTime(2025, 6, 1, 7, 0);
      final next = scheduler.nextOccurrence(
        recurrence: ReminderRecurrence(type: RecurrenceType.daily),
        hour: 8,
        minute: 30,
        after: localNow,
      );
      expect(next!.hour, 8);
      expect(next.minute, 30);
      expect(next.day, 1);
    });

    test(
      'expired one-time reminder in the past returns null (no phantom repeat)',
      () {
        final past = DateTime(2024, 1, 1, 10, 0);
        final now = DateTime(2025, 1, 1, 10, 0);
        final next = scheduler.nextOccurrence(
          recurrence: ReminderRecurrence(type: RecurrenceType.oneTime),
          hour: 10,
          minute: 0,
          after: now,
          oneTimeAt: past,
        );
        expect(next, isNull);
      },
    );
  });
}
