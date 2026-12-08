import 'package:decimal/decimal.dart';

/// A tradable instrument in the mock universe.
class Stock {
  const Stock({
    required this.symbol,
    required this.name,
    required this.previousClose,
    required this.volatilityBps,
  });

  final String symbol;
  final String name;

  /// Yesterday's close. `change` and `change %` are always measured against
  /// this, so they stay meaningful across app restarts.
  final Decimal previousClose;

  /// Typical size of a single tick, in basis points of the price. Large caps
  /// move less per tick than mid caps, which makes the feed look plausible.
  final int volatilityBps;
}

/// The 10 instruments used everywhere in the app.
final List<Stock> kStockUniverse = List.unmodifiable([
  _stock('RELIANCE', 'Reliance Industries', '2945.60', 12),
  _stock('TCS', 'Tata Consultancy Services', '3880.25', 10),
  _stock('INFY', 'Infosys', '1642.80', 14),
  _stock('HDFCBANK', 'HDFC Bank', '1498.55', 9),
  _stock('ICICIBANK', 'ICICI Bank', '1145.30', 11),
  _stock('SBIN', 'State Bank of India', '812.45', 16),
  _stock('ITC', 'ITC', '438.60', 13),
  _stock('LT', 'Larsen & Toubro', '3562.15', 12),
  _stock('BHARTIARTL', 'Bharti Airtel', '1398.90', 11),
  _stock('AXISBANK', 'Axis Bank', '1072.35', 15),
]);

final Map<String, Stock> kStockBySymbol = Map.unmodifiable({
  for (final stock in kStockUniverse) stock.symbol: stock,
});

Stock _stock(String symbol, String name, String close, int volatilityBps) => Stock(
  symbol: symbol,
  name: name,
  previousClose: Decimal.parse(close),
  volatilityBps: volatilityBps,
);
