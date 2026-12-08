import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';
import 'package:trading_app/data/market/feed_settings.dart';
import 'package:trading_app/data/market/market_feed.dart';
import 'package:trading_app/data/models/quote.dart';
import 'package:trading_app/data/models/stock.dart';

/// A feed whose prices the test sets by hand.
///
/// Having [MarketFeed] as an interface is what makes this possible: everything
/// downstream of the feed can be tested against exact prices instead of
/// against a random walk.
class FakeMarketFeed implements MarketFeed {
  FakeMarketFeed() {
    for (final stock in universe) {
      _quotes[stock.symbol] = ValueNotifier(
        Quote.initial(
          symbol: stock.symbol,
          price: stock.previousClose,
          previousClose: stock.previousClose,
        ),
      );
    }
  }

  final Map<String, ValueNotifier<Quote>> _quotes = {};
  final _Notifier _batches = _Notifier();

  @override
  List<Stock> get universe => kStockUniverse;

  @override
  final FeedSettings settings = FeedSettings();

  @override
  Listenable get batches => _batches;

  @override
  Quote quoteOf(String symbol) => _quotes[symbol]!.value;

  @override
  ValueListenable<Quote> listenableOf(String symbol) => _quotes[symbol]!;

  @override
  Map<String, Decimal> priceSnapshot() => {
    for (final entry in _quotes.entries) entry.key: entry.value.value.ltp,
  };

  /// Publishes exact prices, then one batch notification — the same contract
  /// the real feed honours on every flush.
  void setPrices(Map<String, String> prices) {
    prices.forEach((symbol, price) {
      final notifier = _quotes[symbol]!;
      notifier.value = notifier.value.tick(Decimal.parse(price));
    });
    _batches.notify();
  }

  @override
  void start() {}

  @override
  void stop() {}

  @override
  void dispose() {}
}

class _Notifier extends ChangeNotifier {
  void notify() => notifyListeners();
}
