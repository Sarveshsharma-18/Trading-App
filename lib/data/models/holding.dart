import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';

import '../../core/money.dart';

/// A position in one symbol.
///
/// [avgCost] is kept at [kAvgCostScale] digits so that averaging many fills
/// does not lose paise; it is rounded only for display.
@immutable
class Holding {
  const Holding({required this.symbol, required this.quantity, required this.avgCost});

  final String symbol;
  final int quantity;
  final Decimal avgCost;

  /// What the position cost, in rupees.
  Decimal get invested => (avgCost * Decimal.fromInt(quantity)).asMoney;

  Decimal currentValue(Decimal ltp) => (ltp * Decimal.fromInt(quantity)).asMoney;

  Decimal unrealisedPnl(Decimal ltp) => currentValue(ltp) - invested;

  Decimal unrealisedPnlPercent(Decimal ltp) => percentOf(unrealisedPnl(ltp), invested);

  /// Adds a buy fill, recomputing the weighted average cost.
  Holding applyBuy(int qty, Decimal price) {
    final newQuantity = quantity + qty;
    final totalCost = avgCost * Decimal.fromInt(quantity) + price * Decimal.fromInt(qty);
    return Holding(
      symbol: symbol,
      quantity: newQuantity,
      avgCost: (totalCost / Decimal.fromInt(newQuantity))
          .toDecimal(scaleOnInfinitePrecision: kRatioScale)
          .round(scale: kAvgCostScale),
    );
  }

  /// Removes a sell fill. Average cost is unchanged by a sale; only the
  /// quantity shrinks. Returns null once the position is fully closed.
  Holding? applySell(int qty) {
    final remaining = quantity - qty;
    if (remaining <= 0) return null;
    return Holding(symbol: symbol, quantity: remaining, avgCost: avgCost);
  }

  Map<String, dynamic> toJson() => {
    'symbol': symbol,
    'quantity': quantity,
    'avgCost': avgCost.toString(),
  };

  factory Holding.fromJson(Map<String, dynamic> json) => Holding(
    symbol: json['symbol'] as String,
    quantity: (json['quantity'] as num).toInt(),
    avgCost: Decimal.parse(json['avgCost'] as String),
  );
}
