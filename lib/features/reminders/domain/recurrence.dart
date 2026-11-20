import 'dart:convert';

/// Independent recurrence configuration for a single reminder.
enum RecurrenceType { oneTime, daily, weekly, monthly, custom }

enum IntervalUnit { days, weeks, months }

/// Recurrence settings for one reminder.
///
/// **Monthly / custom-monthly missing dates:** if the target day-of-month does
/// not exist in a month (e.g. 31 in February), that month is **skipped**. The
/// occurrence is never clamped to the last day of the month and never allowed
/// to overflow via [DateTime] month arithmetic into a later month.
///
/// **Custom intervals:** every-N-day / week / month schedules are anchored to
/// [anchorAt]. Later [RecurrenceScheduler.nextOccurrence] calls advance in
/// fixed steps from that anchor so the phase does not drift.
class ReminderRecurrence {
  ReminderRecurrence._({
    required this.type,
    required this.weekdays,
    required this.dayOfMonth,
    required this.interval,
    required this.intervalUnit,
    required this.anchorAt,
  });

  /// Creates a validated recurrence. Throws [ArgumentError] if invalid.
  factory ReminderRecurrence({
    required RecurrenceType type,
    List<int> weekdays = const [],
    int? dayOfMonth,
    int interval = 1,
    IntervalUnit intervalUnit = IntervalUnit.days,
    DateTime? anchorAt,
  }) {
    // Reject out-of-range inputs explicitly (do not silently drop/clamp here).
    for (final day in weekdays) {
      if (day < 1 || day > 7) {
        throw ArgumentError.value(day, 'weekdays', 'each weekday must be 1–7');
      }
    }
    if (interval < 1) {
      throw ArgumentError.value(interval, 'interval', 'must be >= 1');
    }

    final normalizedWeekdays = normalizeWeekdays(weekdays);

    validate(
      type: type,
      weekdays: normalizedWeekdays,
      dayOfMonth: dayOfMonth,
      interval: interval,
    );

    return ReminderRecurrence._(
      type: type,
      weekdays: normalizedWeekdays,
      dayOfMonth: dayOfMonth,
      interval: interval,
      intervalUnit: intervalUnit,
      anchorAt: anchorAt,
    );
  }

  final RecurrenceType type;

  /// Monday=1 … Sunday=7 (matches [DateTime.weekday]). Sorted, unique.
  final List<int> weekdays;

  /// 1–31 for monthly; missing dates skip that month.
  final int? dayOfMonth;

  /// For custom interval schedules (every N days/weeks/months). Always >= 1.
  final int interval;
  final IntervalUnit intervalUnit;

  /// Anchor for custom every-N schedules (local or UTC; compared in local).
  final DateTime? anchorAt;

  bool get usesWeekdaySelection =>
      type == RecurrenceType.weekly ||
      (type == RecurrenceType.custom && weekdays.isNotEmpty);

  bool get usesIntervalAnchor =>
      type == RecurrenceType.custom && weekdays.isEmpty;

  ReminderRecurrence copyWith({
    RecurrenceType? type,
    List<int>? weekdays,
    int? dayOfMonth,
    bool clearDayOfMonth = false,
    int? interval,
    IntervalUnit? intervalUnit,
    DateTime? anchorAt,
    bool clearAnchorAt = false,
  }) {
    return ReminderRecurrence(
      type: type ?? this.type,
      weekdays: weekdays ?? this.weekdays,
      dayOfMonth: clearDayOfMonth ? null : (dayOfMonth ?? this.dayOfMonth),
      interval: interval ?? this.interval,
      intervalUnit: intervalUnit ?? this.intervalUnit,
      anchorAt: clearAnchorAt ? null : (anchorAt ?? this.anchorAt),
    );
  }

  /// Returns a human-readable error, or null if valid.
  static String? validationError({
    required RecurrenceType type,
    List<int> weekdays = const [],
    int? dayOfMonth,
    int interval = 1,
  }) {
    try {
      validate(
        type: type,
        weekdays: weekdays,
        dayOfMonth: dayOfMonth,
        interval: interval,
      );
      return null;
    } on ArgumentError catch (e) {
      return e.message?.toString() ?? 'Invalid recurrence';
    }
  }

  static void validate({
    required RecurrenceType type,
    required List<int> weekdays,
    required int? dayOfMonth,
    required int interval,
  }) {
    for (final day in weekdays) {
      if (day < 1 || day > 7) {
        throw ArgumentError.value(day, 'weekdays', 'each weekday must be 1–7');
      }
    }

    if (interval < 1) {
      throw ArgumentError.value(interval, 'interval', 'must be >= 1');
    }

    switch (type) {
      case RecurrenceType.weekly:
        if (weekdays.isEmpty) {
          throw ArgumentError(
            'Weekly recurrence requires at least one weekday (1–7)',
          );
        }
      case RecurrenceType.monthly:
        if (dayOfMonth == null || dayOfMonth < 1 || dayOfMonth > 31) {
          throw ArgumentError('Monthly dayOfMonth must be between 1 and 31');
        }
      case RecurrenceType.custom:
        if (weekdays.isEmpty && interval < 1) {
          throw ArgumentError('Custom interval must be >= 1');
        }
        if (weekdays.isNotEmpty) {
          for (final day in weekdays) {
            if (day < 1 || day > 7) {
              throw ArgumentError.value(
                day,
                'weekdays',
                'each weekday must be 1–7',
              );
            }
          }
        }
      case RecurrenceType.oneTime:
      case RecurrenceType.daily:
        break;
    }
  }

  /// Keeps unique weekdays in 1–7, sorted ascending.
  static List<int> normalizeWeekdays(List<int> weekdays) {
    final filtered = weekdays.where((d) => d >= 1 && d <= 7).toSet().toList()
      ..sort();
    return List.unmodifiable(filtered);
  }

  String toJson() => jsonEncode({
    'type': type.name,
    'weekdays': weekdays,
    'dayOfMonth': dayOfMonth,
    'interval': interval,
    'intervalUnit': intervalUnit.name,
    if (anchorAt != null) 'anchorAt': anchorAt!.toIso8601String(),
  });

  /// Safe deserialize. Never throws; sanitizes unknown/malformed data.
  factory ReminderRecurrence.fromJson(String raw) {
    try {
      if (raw.trim().isEmpty || raw.trim() == '{}') {
        return ReminderRecurrence(type: RecurrenceType.daily);
      }

      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return ReminderRecurrence(type: RecurrenceType.daily);
      }
      final map = Map<String, dynamic>.from(decoded);

      final type = _parseType(map['type']) ?? RecurrenceType.daily;
      final weekdays = normalizeWeekdays(_parseIntList(map['weekdays']));

      var dayOfMonth = _parseInt(map['dayOfMonth']);
      if (dayOfMonth != null && (dayOfMonth < 1 || dayOfMonth > 31)) {
        dayOfMonth = null;
      }
      if (type == RecurrenceType.monthly && dayOfMonth == null) {
        dayOfMonth = 1;
      }

      var interval = _parseInt(map['interval']) ?? 1;
      if (interval < 1) interval = 1;

      final intervalUnit =
          _parseIntervalUnit(map['intervalUnit']) ?? IntervalUnit.days;
      final anchorAt = _parseDateTime(map['anchorAt']);

      // Prefer a valid config; fall back safely if stored data is incomplete.
      final error = validationError(
        type: type,
        weekdays: weekdays,
        dayOfMonth: dayOfMonth,
        interval: interval,
      );
      if (error != null) {
        if (type == RecurrenceType.weekly && weekdays.isEmpty) {
          return ReminderRecurrence(type: RecurrenceType.daily);
        }
        if (type == RecurrenceType.monthly) {
          return ReminderRecurrence(
            type: RecurrenceType.monthly,
            dayOfMonth:
                (dayOfMonth != null && dayOfMonth >= 1 && dayOfMonth <= 31)
                ? dayOfMonth
                : 1,
          );
        }
        return ReminderRecurrence(type: RecurrenceType.daily);
      }

      return ReminderRecurrence(
        type: type,
        weekdays: weekdays,
        dayOfMonth: dayOfMonth,
        interval: interval,
        intervalUnit: intervalUnit,
        anchorAt: anchorAt,
      );
    } catch (_) {
      return ReminderRecurrence(type: RecurrenceType.daily);
    }
  }

  static RecurrenceType? _parseType(Object? raw) {
    if (raw is! String) return null;
    for (final value in RecurrenceType.values) {
      if (value.name == raw) return value;
    }
    return null;
  }

  static IntervalUnit? _parseIntervalUnit(Object? raw) {
    if (raw is! String) return null;
    for (final value in IntervalUnit.values) {
      if (value.name == raw) return value;
    }
    return null;
  }

  static int? _parseInt(Object? raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw);
    return null;
  }

  static List<int> _parseIntList(Object? raw) {
    if (raw is! List) return const [];
    final result = <int>[];
    for (final item in raw) {
      final value = _parseInt(item);
      if (value != null) result.add(value);
    }
    return result;
  }

  static DateTime? _parseDateTime(Object? raw) {
    if (raw is! String || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  String get summary {
    switch (type) {
      case RecurrenceType.oneTime:
        return 'One time';
      case RecurrenceType.daily:
        return 'Every day';
      case RecurrenceType.weekly:
        if (weekdays.isEmpty) return 'Weekly';
        final labels = [...weekdays]..sort();
        return 'Every ${labels.map(_weekdayName).join(' and ')}';
      case RecurrenceType.monthly:
        final day = dayOfMonth ?? 1;
        return 'Monthly on the ${_ordinal(day)}';
      case RecurrenceType.custom:
        if (weekdays.isNotEmpty) {
          final labels = [...weekdays]..sort();
          return 'Every ${labels.map(_weekdayName).join(' and ')}';
        }
        final unit = switch (intervalUnit) {
          IntervalUnit.days => interval == 1 ? 'day' : 'days',
          IntervalUnit.weeks => interval == 1 ? 'week' : 'weeks',
          IntervalUnit.months => interval == 1 ? 'month' : 'months',
        };
        return 'Every $interval $unit';
    }
  }

  static String _weekdayName(int weekday) {
    const names = {
      1: 'Monday',
      2: 'Tuesday',
      3: 'Wednesday',
      4: 'Thursday',
      5: 'Friday',
      6: 'Saturday',
      7: 'Sunday',
    };
    return names[weekday] ?? 'Day $weekday';
  }

  static String _ordinal(int day) {
    if (day >= 11 && day <= 13) return '${day}th';
    return switch (day % 10) {
      1 => '${day}st',
      2 => '${day}nd',
      3 => '${day}rd',
      _ => '${day}th',
    };
  }
}

/// Computes the next local wall-clock occurrence after [after].
///
/// Calendar-day math uses `DateTime(year, month, day ± n, hour, minute)` so the
/// configured local time is preserved across DST transitions instead of adding
/// fixed 24-hour [Duration]s.
class RecurrenceScheduler {
  const RecurrenceScheduler();

  DateTime? nextOccurrence({
    required ReminderRecurrence recurrence,
    required int hour,
    required int minute,
    required DateTime after,
    DateTime? oneTimeAt,
  }) {
    _validateClock(hour, minute);
    ReminderRecurrence.validate(
      type: recurrence.type,
      weekdays: recurrence.weekdays,
      dayOfMonth: recurrence.dayOfMonth,
      interval: recurrence.interval,
    );

    final localAfter = after.isUtc ? after.toLocal() : after;

    switch (recurrence.type) {
      case RecurrenceType.oneTime:
        if (oneTimeAt == null) return null;
        final at = oneTimeAt.isUtc ? oneTimeAt.toLocal() : oneTimeAt;
        return at.isAfter(localAfter) ? at : null;

      case RecurrenceType.daily:
        return _nextDaily(localAfter, hour, minute);

      case RecurrenceType.weekly:
        return _nextWeekly(localAfter, hour, minute, recurrence.weekdays);

      case RecurrenceType.monthly:
        return _nextMonthly(localAfter, hour, minute, recurrence.dayOfMonth!);

      case RecurrenceType.custom:
        if (recurrence.weekdays.isNotEmpty) {
          return _nextWeekly(localAfter, hour, minute, recurrence.weekdays);
        }
        return _nextAnchoredInterval(
          after: localAfter,
          hour: hour,
          minute: minute,
          interval: recurrence.interval,
          unit: recurrence.intervalUnit,
          anchor: recurrence.anchorAt,
        );
    }
  }

  void _validateClock(int hour, int minute) {
    if (hour < 0 || hour > 23) {
      throw ArgumentError.value(hour, 'hour', 'must be 0–23');
    }
    if (minute < 0 || minute > 59) {
      throw ArgumentError.value(minute, 'minute', 'must be 0–59');
    }
  }

  /// Local wall-clock on a calendar day (no UTC conversion).
  DateTime _atLocalTime(int year, int month, int day, int hour, int minute) =>
      DateTime(year, month, day, hour, minute);

  int _daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

  DateTime _addCalendarDays(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);

  DateTime _nextDaily(DateTime after, int hour, int minute) {
    var candidate = _atLocalTime(
      after.year,
      after.month,
      after.day,
      hour,
      minute,
    );
    if (!candidate.isAfter(after)) {
      final nextDay = _addCalendarDays(after, 1);
      candidate = _atLocalTime(
        nextDay.year,
        nextDay.month,
        nextDay.day,
        hour,
        minute,
      );
    }
    return candidate;
  }

  DateTime _nextWeekly(
    DateTime after,
    int hour,
    int minute,
    List<int> weekdays,
  ) {
    final selected = ReminderRecurrence.normalizeWeekdays(weekdays).toSet();
    if (selected.isEmpty) {
      throw ArgumentError('Weekly recurrence requires at least one weekday');
    }

    for (var offset = 0; offset < 14; offset++) {
      final day = _addCalendarDays(after, offset);
      if (!selected.contains(day.weekday)) continue;
      final candidate = _atLocalTime(
        day.year,
        day.month,
        day.day,
        hour,
        minute,
      );
      if (candidate.isAfter(after)) return candidate;
    }

    throw StateError('Unable to find next weekly occurrence');
  }

  /// Monthly: if [dayOfMonth] does not exist in a month, skip that month.
  DateTime _nextMonthly(DateTime after, int hour, int minute, int dayOfMonth) {
    if (dayOfMonth < 1 || dayOfMonth > 31) {
      throw ArgumentError.value(dayOfMonth, 'dayOfMonth', 'must be 1–31');
    }

    var year = after.year;
    var month = after.month;

    for (var i = 0; i < 48; i++) {
      final daysInMonth = _daysInMonth(year, month);
      if (dayOfMonth <= daysInMonth) {
        final candidate = _atLocalTime(year, month, dayOfMonth, hour, minute);
        if (candidate.isAfter(after)) return candidate;
      }
      month += 1;
      if (month > 12) {
        month = 1;
        year += 1;
      }
    }

    throw StateError('Unable to find next monthly occurrence');
  }

  DateTime _nextAnchoredInterval({
    required DateTime after,
    required int hour,
    required int minute,
    required int interval,
    required IntervalUnit unit,
    required DateTime? anchor,
  }) {
    if (interval < 1) {
      throw ArgumentError.value(interval, 'interval', 'must be >= 1');
    }
    if (anchor == null) {
      throw ArgumentError(
        'Custom interval recurrence requires an anchorAt timestamp',
      );
    }

    final anchorLocal = anchor.isUtc ? anchor.toLocal() : anchor;

    return switch (unit) {
      IntervalUnit.days => _nextAnchoredDays(
        after,
        hour,
        minute,
        interval,
        anchorLocal,
      ),
      IntervalUnit.weeks => _nextAnchoredDays(
        after,
        hour,
        minute,
        interval * 7,
        anchorLocal,
      ),
      IntervalUnit.months => _nextAnchoredMonths(
        after,
        hour,
        minute,
        interval,
        anchorLocal,
      ),
    };
  }

  DateTime _nextAnchoredDays(
    DateTime after,
    int hour,
    int minute,
    int stepDays,
    DateTime anchorLocal,
  ) {
    var day = DateTime(anchorLocal.year, anchorLocal.month, anchorLocal.day);
    final afterDay = DateTime(after.year, after.month, after.day);

    if (afterDay.isAfter(day)) {
      final approx = afterDay.difference(day).inDays;
      final steps = approx ~/ stepDays;
      day = _addCalendarDays(day, steps * stepDays);
    }

    for (var i = 0; i < 100000; i++) {
      final candidate = _atLocalTime(
        day.year,
        day.month,
        day.day,
        hour,
        minute,
      );
      if (candidate.isAfter(after)) return candidate;
      day = _addCalendarDays(day, stepDays);
    }

    throw StateError('Unable to find next anchored day occurrence');
  }

  /// Advances in steps of [stepMonths] from the anchor month.
  ///
  /// If the anchor day-of-month does not exist in a target month, that step is
  /// skipped (same rule as monthly recurrence). Never uses overflowing
  /// `DateTime(year, month, day)` construction that would silently land in a
  /// later month (e.g. Jan 31 + 1 month → March).
  DateTime _nextAnchoredMonths(
    DateTime after,
    int hour,
    int minute,
    int stepMonths,
    DateTime anchorLocal,
  ) {
    final dayOfMonth = anchorLocal.day;
    var year = anchorLocal.year;
    var month = anchorLocal.month;

    // Fast-forward whole steps while clearly before the after month.
    final afterMonths = after.year * 12 + (after.month - 1);
    final anchorMonths = year * 12 + (month - 1);
    if (afterMonths > anchorMonths) {
      final delta = afterMonths - anchorMonths;
      final steps = delta ~/ stepMonths;
      final advanced = anchorMonths + steps * stepMonths;
      year = advanced ~/ 12;
      month = (advanced % 12) + 1;
    }

    for (var i = 0; i < 240; i++) {
      final daysInMonth = _daysInMonth(year, month);
      if (dayOfMonth <= daysInMonth) {
        final candidate = _atLocalTime(year, month, dayOfMonth, hour, minute);
        if (candidate.isAfter(after)) return candidate;
      }

      month += stepMonths;
      while (month > 12) {
        month -= 12;
        year += 1;
      }
    }

    throw StateError('Unable to find next anchored monthly occurrence');
  }

  /// First future occurrence used as the custom-interval anchor when creating
  /// or editing a reminder.
  DateTime initialAnchor({
    required ReminderRecurrence recurrence,
    required int hour,
    required int minute,
    required DateTime after,
  }) {
    _validateClock(hour, minute);
    final localAfter = after.isUtc ? after.toLocal() : after;

    if (recurrence.usesWeekdaySelection) {
      return _nextWeekly(localAfter, hour, minute, recurrence.weekdays);
    }

    // Seed with today at the configured local time (or tomorrow if already past).
    var seed = _atLocalTime(
      localAfter.year,
      localAfter.month,
      localAfter.day,
      hour,
      minute,
    );
    if (!seed.isAfter(localAfter)) {
      final nextDay = _addCalendarDays(localAfter, 1);
      seed = _atLocalTime(
        nextDay.year,
        nextDay.month,
        nextDay.day,
        hour,
        minute,
      );
    }

    // For month intervals, prefer the configured day-of-month when monthly-like;
    // custom months use the seed's day as the anchor day-of-month.
    return seed;
  }
}
