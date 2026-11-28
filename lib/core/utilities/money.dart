import 'package:intl/intl.dart';

import '../constants/app_constants.dart';

/// Exact money helpers using integer minor units (never binary floats).
final class Money {
  const Money._(this.minorUnits);

  final int minorUnits;

  factory Money.fromMinorUnits(int minorUnits) => Money._(minorUnits);

  /// Parses user input like "250" or "250.50" into minor units.
  /// Returns null if invalid.
  static Money? tryParse(String raw, {int scale = AppConstants.moneyScale}) {
    final trimmed = raw.trim().replaceAll(',', '');
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('-')) return null;

    final match = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(trimmed);
    if (match == null) return null;

    final whole = int.parse(match.group(1)!);
    final fraction = match.group(2);
    var fractionValue = 0;
    if (fraction != null) {
      fractionValue = int.parse(fraction.padRight(2, '0'));
    }

    final maxWhole = (1 << 62) ~/ scale;
    if (whole > maxWhole) return null;

    return Money._(whole * scale + fractionValue);
  }

  Money operator +(Money other) => Money._(minorUnits + other.minorUnits);

  Money operator -(Money other) => Money._(minorUnits - other.minorUnits);

  bool get isZero => minorUnits == 0;
  bool get isNegative => minorUnits < 0;
  bool get isPositive => minorUnits > 0;

  String format({
    String symbol = AppConstants.defaultCurrencySymbol,
    bool showSymbol = true,
  }) {
    final sign = minorUnits < 0 ? '-' : '';
    final abs = minorUnits.abs();
    final whole = abs ~/ AppConstants.moneyScale;
    final fraction = abs % AppConstants.moneyScale;
    final wholeFormatted = NumberFormat('#,##0').format(whole);
    final fractionPart = fraction.toString().padLeft(2, '0');
    final amount = '$wholeFormatted.$fractionPart';
    if (!showSymbol) return '$sign$amount';
    return '$sign$symbol $amount';
  }

  @override
  String toString() => 'Money($minorUnits)';

  @override
  bool operator ==(Object other) =>
      other is Money && other.minorUnits == minorUnits;

  @override
  int get hashCode => minorUnits.hashCode;
}
