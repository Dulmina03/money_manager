import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/utilities/money.dart';
import 'package:money_manager/features/forecast/domain/month_end_forecast.dart';

void main() {
  test('projects month-end from elapsed days', () {
    final result = MonthEndForecast.project(
      monthToDateExpense: Money.fromMinorUnits(100000), // Rs. 1,000.00
      asOf: DateTime(2025, 1, 10),
      daysInMonth: 31,
    );

    expect(result, isNotNull);
    expect(result!.elapsedDays, 10);
    expect(result.daysInMonth, 31);
    expect(result.isEstimate, isTrue);
    // 100000 / 10 * 31 = 310000
    expect(result.estimatedMonthEndExpense.minorUnits, 310000);
  });

  test('handles incomplete early month without crash', () {
    final result = MonthEndForecast.project(
      monthToDateExpense: Money.fromMinorUnits(0),
      asOf: DateTime(2025, 2, 1),
      daysInMonth: 28,
    );
    expect(result!.estimatedMonthEndExpense.minorUnits, 0);
  });

  test('rejects invalid month length', () {
    expect(
      MonthEndForecast.project(
        monthToDateExpense: Money.fromMinorUnits(100),
        asOf: DateTime(2025, 1, 1),
        daysInMonth: 0,
      ),
      isNull,
    );
  });
}
