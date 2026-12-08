import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';

import '../core/money.dart';
import '../data/models/holding.dart';
import '../data/models/order.dart';
import '../data/storage/portfolio_repository.dart';
import 'order_ticket.dart';

/// The outcome of submitting an order.
@immutable
class OrderOutcome {
  const OrderOutcome.filled(this.order) : rejectionReason = null;
  const OrderOutcome.rejected(this.rejectionReason) : order = null;

  final OrderRecord? order;
  final String? rejectionReason;

  bool get isFilled => order != null;
}

/// Wallet, holdings and order history.
///
/// This is the only place money changes hands. It re-validates every order
/// against the fill price at the moment of submission, because the LTP the
/// user saw on the ticket may already be gone by the time they tap Buy.
class PortfolioController extends ChangeNotifier {
  PortfolioController(this._repository) {
    final state = _repository.load();
    _walletBalance = state.walletBalance;
    _holdings = Map.of(state.holdings);
    _orders = List.of(state.orders);
  }

  final PortfolioRepository _repository;

  late Decimal _walletBalance;
  Decimal get walletBalance => _walletBalance;

  late Map<String, Holding> _holdings;
  Map<String, Holding> get holdings => Map.unmodifiable(_holdings);

  late List<OrderRecord> _orders;

  /// Order history, newest first.
  List<OrderRecord> get orders => List.unmodifiable(_orders.reversed);

  Holding? holdingOf(String symbol) => _holdings[symbol];

  int quantityHeld(String symbol) => _holdings[symbol]?.quantity ?? 0;

  bool get hasHoldings => _holdings.isNotEmpty;

  /// Total cost of every open position.
  Decimal get totalInvested =>
      _holdings.values.fold(zero, (sum, holding) => sum + holding.invested);

  /// Validates against current state. Used live as the user types.
  OrderValidation validate({
    required String symbol,
    required OrderSide side,
    required String quantityText,
    required Decimal ltp,
  }) => OrderTicket.validate(
    symbol: symbol,
    side: side,
    quantityText: quantityText,
    ltp: ltp,
    walletBalance: _walletBalance,
    quantityHeld: quantityHeld(symbol),
  );

  /// Executes a market order at [fillPrice], which the caller reads from the
  /// feed at the instant of submission.
  OrderOutcome submit({
    required String symbol,
    required OrderSide side,
    required String quantityText,
    required Decimal fillPrice,
  }) {
    final validation = validate(
      symbol: symbol,
      side: side,
      quantityText: quantityText,
      ltp: fillPrice,
    );
    if (!validation.isValid) return OrderOutcome.rejected(validation.error!);

    final quantity = validation.quantity!;
    final value = OrderTicket.orderValue(quantity, fillPrice);

    switch (side) {
      case OrderSide.buy:
        _walletBalance = (_walletBalance - value).asMoney;
        final existing = _holdings[symbol];
        _holdings[symbol] = existing == null
            ? Holding(symbol: symbol, quantity: quantity, avgCost: fillPrice)
            : existing.applyBuy(quantity, fillPrice);
      case OrderSide.sell:
        _walletBalance = (_walletBalance + value).asMoney;
        final reduced = _holdings[symbol]!.applySell(quantity);
        if (reduced == null) {
          // Position fully closed: it leaves Holdings entirely rather than
          // lingering as a zero-quantity row.
          _holdings.remove(symbol);
        } else {
          _holdings[symbol] = reduced;
        }
    }

    final order = OrderRecord(
      id: 'ord_${DateTime.now().microsecondsSinceEpoch}',
      symbol: symbol,
      side: side,
      quantity: quantity,
      price: fillPrice,
      placedAt: DateTime.now(),
    );
    _orders.add(order);

    notifyListeners();
    _persist();
    return OrderOutcome.filled(order);
  }

  /// Restores the opening balance and clears all positions and history.
  void resetAccount() {
    _walletBalance = PortfolioRepository.openingBalance;
    _holdings = {};
    _orders = [];
    notifyListeners();
    _persist();
  }

  void _persist() => _repository.save(
    PortfolioState(walletBalance: _walletBalance, holdings: _holdings, orders: _orders),
  );
}
