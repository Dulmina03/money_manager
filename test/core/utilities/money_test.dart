import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/utilities/money.dart';

void main() {
  group('Money', () {
    test('parses whole amounts into minor units', () {
      expect(Money.tryParse('250')?.minorUnits, 25000);
      expect(Money.tryParse('0')?.minorUnits, 0);
    });

    test('parses decimal amounts and leading-dot decimals', () {
      expect(Money.tryParse('250.5')?.minorUnits, 25050);
      expect(Money.tryParse('250.50')?.minorUnits, 25050);
      expect(Money.tryParse('1.05')?.minorUnits, 105);
      expect(Money.tryParse('.5')?.minorUnits, 50);
      expect(Money.tryParse('.05')?.minorUnits, 5);
      expect(Money.tryParse('1,250.50')?.minorUnits, 125050);
    });

    test('rejects invalid input, malformed commas, and overflow', () {
      expect(Money.tryParse(''), isNull);
      expect(Money.tryParse('.'), isNull);
      expect(Money.tryParse('100.'), isNull);
      expect(Money.tryParse('-10'), isNull);
      expect(Money.tryParse('abc'), isNull);
      expect(Money.tryParse('12.345'), isNull);
      expect(Money.tryParse('1,2,3'), isNull);
      expect(Money.tryParse('1,,000'), isNull);
      expect(Money.tryParse(',500'), isNull);
      expect(Money.tryParse('99999999999999999999999'), isNull);
    });

    test('formats zero and negative amounts cleanly', () {
      expect(Money.fromMinorUnits(0).format(), 'Rs. 0.00');
      expect(Money.fromMinorUnits(-15025).format(), '-Rs. 150.25');
      expect(Money.fromMinorUnits(15025).format(showSymbol: false), '150.25');
    });

    test('formats with currency symbol', () {
      expect(Money.fromMinorUnits(5255000).format(), 'Rs. 52,550.00');
      expect(Money.fromMinorUnits(25000).format(), 'Rs. 250.00');
    });

    test('adds and subtracts exactly', () {
      final a = Money.fromMinorUnits(10050);
      final b = Money.fromMinorUnits(250);
      expect((a + b).minorUnits, 10300);
      expect((a - b).minorUnits, 9800);
    });
  });
}
