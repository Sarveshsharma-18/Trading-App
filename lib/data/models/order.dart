import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';

enum OrderSide {
  buy('BUY'),
  sell('SELL');

  const OrderSide(this.label);
  final String label;
}

/// An executed order. Orders are immutable history: once filled, nothing in
/// the app rewrites them.
@immutable
class OrderRecord {
  const OrderRecord({
    required this.id,
    required this.symbol,
    required this.side,
    required this.quantity,
    required this.price,
    required this.placedAt,
  });

  final String id;
  final String symbol;
  final OrderSide side;
  final int quantity;

  /// The LTP at the moment of submission; the order filled here.
  final Decimal price;

  final DateTime placedAt;

  Decimal get value => price * Decimal.fromInt(quantity);

  Map<String, dynamic> toJson() => {
    'id': id,
    'symbol': symbol,
    'side': side.name,
    'quantity': quantity,
    'price': price.toString(),
    'placedAt': placedAt.toIso8601String(),
  };

  factory OrderRecord.fromJson(Map<String, dynamic> json) => OrderRecord(
    id: json['id'] as String,
    symbol: json['symbol'] as String,
    side: OrderSide.values.byName(json['side'] as String),
    quantity: (json['quantity'] as num).toInt(),
    price: Decimal.parse(json['price'] as String),
    placedAt: DateTime.parse(json['placedAt'] as String),
  );
}
