/// Money math for the whole app.
///
/// Every rupee amount is a [Decimal]. `double` is never used to hold or
/// compute money: base-2 doubles cannot represent 0.1 exactly, so repeated
/// buys/sells would slowly drift and the user would eventually see a total
/// that does not match the sum of the rows. [Decimal] is exact base-10
/// arithmetic, so the invariant "summary == sum of rows" holds forever.
library;

import 'package:decimal/decimal.dart';

/// Prices are quoted to paise.
const int kPriceScale = 2;

/// Average cost keeps extra digits so that averaging many fills does not
/// accumulate rounding error. Only the displayed value is rounded to paise.
const int kAvgCostScale = 4;

/// Working scale for divisions, which are the only operation that can produce
/// a non-terminating decimal.
const int kRatioScale = 10;

final Decimal zero = Decimal.zero;
final Decimal _hundred = Decimal.fromInt(100);

extension DecimalMoney on Decimal {
  /// Rounds to paise, the precision a price or a cash amount is settled at.
  Decimal get asMoney => round(scale: kPriceScale);

  bool get isPositive => sign > 0;
  bool get isNegative => sign < 0;
  bool get isZero => sign == 0;
}

/// `part / whole * 100`, guarding against a zero denominator.
Decimal percentOf(Decimal part, Decimal whole) {
  if (whole.isZero) return zero;
  final ratio = (part / whole).toDecimal(scaleOnInfinitePrecision: kRatioScale);
  return (ratio * _hundred).round(scale: kPriceScale);
}

/// Parses user input that must be a whole number of shares.
///
/// Returns null for anything that is not a plain integer, which is what the
/// order ticket needs to reject fractional quantities.
int? tryParseQuantity(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  return int.tryParse(text);
}

/// Formats [value] with Indian digit grouping (12,34,567.89).
///
/// The grouping is done on the exact decimal string rather than by handing the
/// value to `NumberFormat`, which would require a lossy `toDouble()` first.
String formatAmount(
  Decimal value, {
  int decimals = kPriceScale,
  bool showSign = false,
  String symbol = '',
}) {
  final rounded = value.round(scale: decimals);
  final negative = rounded.isNegative;
  final digits = rounded.abs().toStringAsFixed(decimals);
  final dot = digits.indexOf('.');
  final whole = dot == -1 ? digits : digits.substring(0, dot);
  final fraction = dot == -1 ? '' : digits.substring(dot);

  final sign = negative
      ? '-'
      : showSign && !rounded.isZero
      ? '+'
      : '';
  return '$sign$symbol${_groupIndian(whole)}$fraction';
}

/// `₹12,34,567.89`
String formatInr(Decimal value, {bool showSign = false, int decimals = kPriceScale}) =>
    formatAmount(value, decimals: decimals, showSign: showSign, symbol: '₹');

/// `+1.24%`
String formatPercent(Decimal value, {bool showSign = true}) =>
    '${formatAmount(value, showSign: showSign)}%';

/// Groups the integer part the Indian way: last three digits, then pairs.
String _groupIndian(String whole) {
  if (whole.length <= 3) return whole;
  final head = whole.substring(0, whole.length - 3);
  final tail = whole.substring(whole.length - 3);
  final buffer = StringBuffer();
  for (var i = 0; i < head.length; i++) {
    if (i > 0 && (head.length - i) % 2 == 0) buffer.write(',');
    buffer.write(head[i]);
  }
  return '$buffer,$tail';
}
