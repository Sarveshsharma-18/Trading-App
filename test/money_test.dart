import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/money.dart';

void main() {
  group('decimal money', () {
    test('repeated addition does not drift the way doubles do', () {
      var total = Decimal.zero;
      for (var i = 0; i < 10; i++) {
        total += Decimal.parse('0.1');
      }
      expect(total, Decimal.parse('1.0'));

      // The same loop in double arithmetic, for contrast.
      var drifting = 0.0;
      for (var i = 0; i < 10; i++) {
        drifting += 0.1;
      }
      expect(drifting == 1.0, isFalse);
    });

    test('percentOf is exact and guards a zero denominator', () {
      expect(percentOf(Decimal.parse('50'), Decimal.parse('200')), Decimal.parse('25'));
      expect(percentOf(Decimal.parse('-12.5'), Decimal.parse('500')), Decimal.parse('-2.5'));
      expect(percentOf(Decimal.parse('10'), Decimal.zero), Decimal.zero);
    });
  });

  group('formatting', () {
    test('groups digits the Indian way', () {
      expect(formatInr(Decimal.parse('1234567.89')), '₹12,34,567.89');
      expect(formatInr(Decimal.parse('999.5')), '₹999.50');
      expect(formatInr(Decimal.parse('100000')), '₹1,00,000.00');
      expect(formatInr(Decimal.parse('1234567890.12')), '₹1,23,45,67,890.12');
    });

    test('signs negatives and, on request, positives', () {
      expect(formatInr(Decimal.parse('-4500.5'), showSign: true), '-₹4,500.50');
      expect(formatInr(Decimal.parse('4500.5'), showSign: true), '+₹4,500.50');
      expect(formatInr(Decimal.zero, showSign: true), '₹0.00');
      expect(formatPercent(Decimal.parse('-1.25')), '-1.25%');
    });
  });

  group('quantity parsing', () {
    test('accepts only whole numbers', () {
      expect(tryParseQuantity(' 12 '), 12);
      expect(tryParseQuantity('2.5'), isNull);
      expect(tryParseQuantity(''), isNull);
      expect(tryParseQuantity('abc'), isNull);
      expect(tryParseQuantity('-3'), -3);
    });
  });
}
