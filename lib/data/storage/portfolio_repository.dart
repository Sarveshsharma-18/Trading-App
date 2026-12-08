import 'package:decimal/decimal.dart';

import '../models/holding.dart';
import '../models/order.dart';
import '../models/stock.dart';
import 'key_value_store.dart';

/// The persisted state of the trading account.
class PortfolioState {
  const PortfolioState({
    required this.walletBalance,
    required this.holdings,
    required this.orders,
  });

  final Decimal walletBalance;
  final Map<String, Holding> holdings;
  final List<OrderRecord> orders;
}

/// Reads and writes wallet, holdings and order history.
class PortfolioRepository {
  PortfolioRepository(this._store);

  static const String _walletKey = 'wallet.v1';
  static const String _holdingsKey = 'holdings.v1';
  static const String _ordersKey = 'orders.v1';

  /// Opening balance for a brand new account.
  static final Decimal openingBalance = Decimal.parse('1000000.00');

  final KeyValueStore _store;

  PortfolioState load() => PortfolioState(
    walletBalance: _loadWallet(),
    holdings: _loadHoldings(),
    orders: _loadOrders(),
  );

  Decimal _loadWallet() {
    final raw = _store.read(_walletKey);
    if (raw is! String) return openingBalance;
    return Decimal.tryParse(raw) ?? openingBalance;
  }

  Map<String, Holding> _loadHoldings() {
    final raw = _store.read(_holdingsKey);
    if (raw is! List) return {};
    try {
      final holdings = raw.cast<Map<String, dynamic>>().map(Holding.fromJson).where(
        (h) => h.quantity > 0 && kStockBySymbol.containsKey(h.symbol),
      );
      return {for (final holding in holdings) holding.symbol: holding};
    } catch (_) {
      return {};
    }
  }

  List<OrderRecord> _loadOrders() {
    final raw = _store.read(_ordersKey);
    if (raw is! List) return [];
    try {
      return raw.cast<Map<String, dynamic>>().map(OrderRecord.fromJson).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> save(PortfolioState state) => Future.wait([
    _store.write(_walletKey, state.walletBalance.toString()),
    _store.write(_holdingsKey, state.holdings.values.map((h) => h.toJson()).toList()),
    _store.write(_ordersKey, state.orders.map((o) => o.toJson()).toList()),
  ]);
}

/// Persists the last price of each symbol.
///
/// Without this, every restart would snap prices back to the previous close
/// and the user's P&L would visibly jump. Restoring the last tape keeps a
/// restart continuous.
class PriceSnapshotRepository {
  PriceSnapshotRepository(this._store);

  static const String _key = 'prices.v1';

  final KeyValueStore _store;

  Map<String, Decimal> load() {
    final raw = _store.read(_key);
    if (raw is! Map) return {};
    final prices = <String, Decimal>{};
    raw.forEach((key, value) {
      if (key is! String || value is! String) return;
      final price = Decimal.tryParse(value);
      if (price != null && price > Decimal.zero) prices[key] = price;
    });
    return prices;
  }

  Future<void> save(Map<String, Decimal> prices) =>
      _store.write(_key, prices.map((symbol, price) => MapEntry(symbol, price.toString())));
}
