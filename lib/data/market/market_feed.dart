import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';

import '../models/quote.dart';
import '../models/stock.dart';
import 'feed_settings.dart';

/// The single source of price data for the entire app.
///
/// Nothing else in the app invents, caches or derives a price: watchlists, the
/// market screen, the order ticket and holdings all read from one instance, so
/// the same symbol can never show two different prices on two screens.
abstract class MarketFeed {
  List<Stock> get universe;

  FeedSettings get settings;

  /// The current quote for [symbol]. Reading this on build is what makes a
  /// screen show live prices immediately on return instead of stale ones.
  Quote quoteOf(String symbol);

  /// Per-symbol listenable. A widget binds to exactly the symbol it displays,
  /// so a tick in RELIANCE cannot rebuild the TCS row.
  ValueListenable<Quote> listenableOf(String symbol);

  /// Fires once per flushed batch of ticks, at most once per frame. Consumers
  /// that depend on *all* prices at once — the portfolio summary, the live
  /// P&L sort — listen here instead of subscribing to ten symbols.
  Listenable get batches;

  /// Last price of every symbol, for persistence.
  Map<String, Decimal> priceSnapshot();

  void start();
  void stop();
  void dispose();
}
