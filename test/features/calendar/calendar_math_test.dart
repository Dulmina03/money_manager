import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/features/calendar/domain/calendar_math.dart';

void main() {
  group('CalendarMath', () {
    test('daysInMonth handles leap and non-leap February', () {
      expect(CalendarMath.daysInMonth(DateTime(2024, 2)), 29);
      expect(CalendarMath.daysInMonth(DateTime(2025, 2)), 28);
      expect(CalendarMath.daysInMonth(DateTime(2025, 1)), 31);
      expect(CalendarMath.daysInMonth(DateTime(2025, 4)), 30);
    });

    test('isLeapYear', () {
      expect(CalendarMath.isLeapYear(2024), isTrue);
      expect(CalendarMath.isLeapYear(1900), isFalse);
      expect(CalendarMath.isLeapYear(2000), isTrue);
      expect(CalendarMath.isLeapYear(2025), isFalse);
    });

    test('monthGrid is Monday-first and padded to full weeks', () {
      // 1 Jan 2025 was a Wednesday → 2 leading blanks (Mon, Tue).
      final grid = CalendarMath.monthGrid(DateTime(2025, 1));
      expect(grid.length % 7, 0);
      expect(grid[0], isNull);
      expect(grid[1], isNull);
      expect(grid[2], DateTime(2025, 1, 1));
      expect(grid.whereType<DateTime>().length, 31);
    });

    test('month boundaries across year change', () {
      final end = CalendarMath.monthEnd(DateTime(2025, 12));
      expect(end, DateTime(2025, 12, 31));
      final nextStart = CalendarMath.monthStart(DateTime(2026, 1));
      expect(nextStart, DateTime(2026, 1, 1));
    });
  });
}
