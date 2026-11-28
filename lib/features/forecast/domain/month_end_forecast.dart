import '../../../core/utilities/money.dart';

/// Estimated month-end spending from a simple linear projection.
///
/// expected = (month-to-date spending / elapsed days) × days in month
/// Clearly an estimate — not a guarantee.
class MonthEndForecast {
  const MonthEndForecast({
    required this.monthToDateExpense,
    required this.estimatedMonthEndExpense,
    required this.elapsedDays,
    required this.daysInMonth,
    required this.isEstimate,
  });

  final Money monthToDateExpense;
  final Money estimatedMonthEndExpense;
  final int elapsedDays;
  final int daysInMonth;
  final bool isEstimate;

  /// Returns null when projection cannot be computed (no elapsed days).
  static MonthEndForecast? project({
    required Money monthToDateExpense,
    required DateTime asOf,
    required int daysInMonth,
  }) {
    if (daysInMonth <= 0) return null;

    final day = asOf.day.clamp(1, daysInMonth);
    if (day <= 0) return null;

    // Avoid divide-by-zero on day 0 edge; day is always >= 1 after clamp.
    final estimatedMinor = (monthToDateExpense.minorUnits * daysInMonth) ~/ day;

    return MonthEndForecast(
      monthToDateExpense: monthToDateExpense,
      estimatedMonthEndExpense: Money.fromMinorUnits(estimatedMinor),
      elapsedDays: day,
      daysInMonth: daysInMonth,
      isEstimate: true,
    );
  }
}
