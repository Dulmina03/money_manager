/// Calendar helpers for month grids, leap years, and day totals.
abstract final class CalendarMath {
  static DateTime monthStart(DateTime month) =>
      DateTime(month.year, month.month, 1);

  static DateTime monthEnd(DateTime month) => DateTime(
    month.year,
    month.month + 1,
    1,
  ).subtract(const Duration(days: 1));

  static int daysInMonth(DateTime month) => monthEnd(month).day;

  static bool isLeapYear(int year) =>
      (year % 4 == 0) && ((year % 100 != 0) || (year % 400 == 0));

  /// Monday-first grid cells for a month (null = padding outside month).
  static List<DateTime?> monthGrid(DateTime month) {
    final start = monthStart(month);
    // Dart weekday: Mon=1 … Sun=7. Convert to 0-based Monday index.
    final leading = start.weekday - 1;
    final totalDays = daysInMonth(month);
    final cells = <DateTime?>[
      for (var i = 0; i < leading; i++) null,
      for (var day = 1; day <= totalDays; day++)
        DateTime(month.year, month.month, day),
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }
    return cells;
  }

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
