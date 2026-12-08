import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';

import '../core/money.dart';
import '../data/models/order.dart';

/// Why an order cannot be submitted.
///
/// Validation returns a reason rather than a bare bool so the ticket can show
/// the user exactly what is wrong, and so the rules can be unit tested without
/// going through the UI.
enum OrderRejection {
  emptyQuantity,
  invalidNumber,
  notAWholeNumber,
  notPositive,
  aboveMaxQuantity,
  insufficientFunds,
  insufficientHoldings,
  noHoldings;

  String message({
    Decimal? shortfall,
    Decimal? available,
    int? held,
    String? symbol,
    int? maxQuantity,
  }) => switch (this) {
    emptyQuantity => 'Enter a quantity',
    invalidNumber => 'Enter a valid quantity',
    notAWholeNumber => 'Quantity must be a whole number of shares',
    notPositive => 'Quantity must be greater than 0',
    aboveMaxQuantity => 'Quantity cannot exceed ${maxQuantity ?? OrderTicket.maxQuantity}',
    insufficientFunds =>
      'Order value exceeds your balance of ${formatInr(available ?? zero)} '
          '(short by ${formatInr(shortfall ?? zero)})',
    insufficientHoldings => 'You hold only ${held ?? 0} share(s) of ${symbol ?? ''}',
    noHoldings => 'You have no ${symbol ?? ''} to sell',
  };
}

/// The result of validating a ticket: either a ready-to-submit order or a
/// reason it was rejected.
@immutable
class OrderValidation {
  const OrderValidation._({this.quantity, this.rejection, this.error});

  const OrderValidation.valid(int quantity) : this._(quantity: quantity);

  OrderValidation.invalid(
    OrderRejection rejection, {
    Decimal? shortfall,
    Decimal? available,
    int? held,
    String? symbol,
  }) : this._(
         rejection: rejection,
         error: rejection.message(
           shortfall: shortfall,
           available: available,
           held: held,
           symbol: symbol,
         ),
       );

  final int? quantity;
  final OrderRejection? rejection;

  /// Human-readable reason, shown inline under the quantity field.
  final String? error;

  bool get isValid => rejection == null;
}

/// Pure validation rules for a market order.
///
/// Kept free of any UI or storage dependency so the same rules run on the
/// ticket as the user types and again at the moment of submission — the LTP
/// can move between those two points, so the check has to be repeated against
/// the fill price rather than trusted from the form.
class OrderTicket {
  const OrderTicket._();

  /// A sanity ceiling; without one a stray paste of a huge number turns into
  /// arithmetic on absurd values.
  static const int maxQuantity = 1000000;

  static OrderValidation validate({
    required String symbol,
    required OrderSide side,
    required String quantityText,
    required Decimal ltp,
    required Decimal walletBalance,
    required int quantityHeld,
  }) {
    final trimmed = quantityText.trim();
    if (trimmed.isEmpty) return OrderValidation.invalid(OrderRejection.emptyQuantity);

    final quantity = tryParseQuantity(trimmed);
    if (quantity == null) {
      // A parseable non-integer ("2.5") is a different mistake from a
      // scribble, and deserves a different message.
      final isFractional = Decimal.tryParse(trimmed) != null;
      return OrderValidation.invalid(
        isFractional ? OrderRejection.notAWholeNumber : OrderRejection.invalidNumber,
      );
    }
    if (quantity <= 0) return OrderValidation.invalid(OrderRejection.notPositive);
    if (quantity > maxQuantity) return OrderValidation.invalid(OrderRejection.aboveMaxQuantity);

    switch (side) {
      case OrderSide.buy:
        final value = orderValue(quantity, ltp);
        if (value > walletBalance) {
          return OrderValidation.invalid(
            OrderRejection.insufficientFunds,
            available: walletBalance,
            shortfall: value - walletBalance,
          );
        }
      case OrderSide.sell:
        if (quantityHeld <= 0) {
          return OrderValidation.invalid(OrderRejection.noHoldings, symbol: symbol);
        }
        if (quantity > quantityHeld) {
          return OrderValidation.invalid(
            OrderRejection.insufficientHoldings,
            held: quantityHeld,
            symbol: symbol,
          );
        }
    }
    return OrderValidation.valid(quantity);
  }

  /// `quantity × price`, settled to paise.
  static Decimal orderValue(int quantity, Decimal price) =>
      (price * Decimal.fromInt(quantity)).asMoney;
}
