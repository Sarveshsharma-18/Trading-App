import 'dart:async';
import 'dart:math';

import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';

import '../../core/frame_scheduler.dart';
import '../models/quote.dart';
import '../models/stock.dart';
import 'feed_settings.dart';
import 'market_feed.dart';

/// A mock exchange feed.
///
/// Two decisions carry the "correct under load" requirement:
///
/// * **Generation is decoupled from delivery.** One timer wakes on a fixed
///   short interval and generates however many ticks the configured rate owes
///   for the elapsed time, rather than one timer per symbol per tick. Raising
///   the rate from 2/sec to 20/sec per symbol costs more arithmetic but not
///   more timers, so the event loop stays clear.
/// * **Delivery is frame-aligned.** Generated ticks land in a pending buffer
///   keyed by symbol and are flushed once per frame. A symbol that ticks 20
///   times in one frame notifies its listeners once, with the newest price.
///   The UI therefore does the same amount of work at 200 ticks/sec as at 20.
class MockMarketFeed implements MarketFeed {
  MockMarketFeed({
    List<Stock>? universe,
    FeedSettings? settings,
    FrameScheduler? scheduler,
    Map<String, Decimal> restoredPrices = const {},
    Random? random,
  }) : universe = universe ?? kStockUniverse,
       settings = settings ?? FeedSettings(),
       _scheduler = scheduler ?? WidgetsFrameScheduler(),
       _random = random ?? Random() {
    for (final stock in this.universe) {
      _quotes[stock.symbol] = ValueNotifier(
        Quote.initial(
          symbol: stock.symbol,
          price: restoredPrices[stock.symbol] ?? stock.previousClose,
          previousClose: stock.previousClose,
        ),
      );
    }
    _order = this.universe.map((s) => s.symbol).toList()..shuffle(_random);
  }

  /// How often the generator wakes. Short enough that ticks arrive smoothly,
  /// long enough that the timer itself is not a load at any rate.
  static const Duration _generationInterval = Duration(milliseconds: 50);

  /// Prices are pulled back towards the previous close by this fraction of the
  /// gap on every tick, so a random walk cannot wander off to zero or infinity
  /// during a long session.
  static const double _meanReversion = 0.02;

  @override
  final List<Stock> universe;

  @override
  final FeedSettings settings;

  final FrameScheduler _scheduler;
  final Random _random;

  final Map<String, ValueNotifier<Quote>> _quotes = {};
  /// Latest generated price per symbol, awaiting the next frame.
  final Map<String, Decimal> _pending = {};
  final _BatchNotifier _batches = _BatchNotifier();

  /// Symbols in shuffled round-robin order, so every symbol gets its share of
  /// ticks while the arrival order still looks random.
  late List<String> _order;
  int _cursor = 0;

  /// Fractional ticks carried between wake-ups, so low rates (0.5/sec) and
  /// rates that do not divide evenly into the interval stay accurate.
  double _tickCredit = 0;

  Timer? _timer;
  bool _disposed = false;

  /// Ticks generated since start. Shown on the debug screen to confirm the
  /// configured rate is actually being produced.
  int get generatedTicks => _generatedTicks;
  int _generatedTicks = 0;

  @override
  Listenable get batches => _batches;

  @override
  Quote quoteOf(String symbol) => _notifier(symbol).value;

  @override
  ValueListenable<Quote> listenableOf(String symbol) => _notifier(symbol);

  ValueNotifier<Quote> _notifier(String symbol) {
    final notifier = _quotes[symbol];
    if (notifier == null) {
      throw ArgumentError.value(symbol, 'symbol', 'Not in the market universe');
    }
    return notifier;
  }

  @override
  Map<String, Decimal> priceSnapshot() => {
    for (final entry in _quotes.entries) entry.key: entry.value.value.ltp,
  };

  @override
  void start() {
    if (_disposed || _timer != null) return;
    _timer = Timer.periodic(_generationInterval, (_) => _generate());
  }

  @override
  void stop() {
    _timer?.cancel();
    _timer = null;
    _tickCredit = 0;
  }

  @override
  void dispose() {
    stop();
    _disposed = true;
    for (final notifier in _quotes.values) {
      notifier.dispose();
    }
    _batches.dispose();
  }

  /// Generates the ticks owed for one interval and buffers them.
  void _generate() {
    if (settings.paused) {
      _tickCredit = 0;
      return;
    }
    _tickCredit +=
        settings.totalTicksPerSecond(universe.length) *
        _generationInterval.inMilliseconds /
        Duration.millisecondsPerSecond;

    final count = _tickCredit.floor();
    if (count <= 0) return;
    _tickCredit -= count;

    for (var i = 0; i < count; i++) {
      final symbol = _order[_cursor];
      _cursor++;
      if (_cursor >= _order.length) {
        _cursor = 0;
        _order.shuffle(_random);
      }
      _pending[symbol] = _nextPrice(symbol);
      _generatedTicks++;
    }
    _scheduler.scheduleFlush(_flush);
  }

  /// Moves one symbol's price by a random amount.
  ///
  /// The size of the move is drawn as a double — it is a random number, not
  /// money — but it is immediately quantised to whole paise and applied with
  /// exact decimal arithmetic, so a price is never anything but exact.
  Decimal _nextPrice(String symbol) {
    // Chain off the pending price, not the last published one: several ticks
    // can land between two frames and each has to build on the previous one,
    // otherwise raising the tick rate would stop moving the price.
    final current = _pending[symbol] ?? _notifier(symbol).value.ltp;
    final stock = kStockBySymbol[symbol]!;
    final price = current.toDouble();
    final close = stock.previousClose.toDouble();

    final shock = _gaussian() * stock.volatilityBps / 10000;
    final pull = (close - price) / close * _meanReversion;
    var deltaPaise = ((shock + pull) * price * 100).round();
    // A tick that does not move the price is not a tick; nudge it a paise so
    // the tape always looks alive.
    if (deltaPaise == 0) deltaPaise = _random.nextBool() ? 1 : -1;

    final next = current + (Decimal.fromInt(deltaPaise) / Decimal.fromInt(100)).toDecimal();
    // Never let the walk wander into nonsense territory.
    final floor = stock.previousClose * Decimal.parse('0.5');
    return next < floor ? floor : next;
  }

  /// Box–Muller: normally distributed moves make the tape look like a market
  /// (mostly small prints, occasional large ones) instead of uniform noise.
  double _gaussian() {
    final u1 = 1 - _random.nextDouble();
    final u2 = _random.nextDouble();
    return sqrt(-2 * log(u1)) * cos(2 * pi * u2);
  }

  /// Publishes the buffered ticks: one notification per symbol, then one
  /// batch notification for the aggregate consumers.
  ///
  /// The published quote is derived here rather than at generation time, so
  /// `previousLtp` — and therefore the flash colour — is measured against the
  /// price the user was actually shown, not against an intermediate price
  /// that was generated and superseded within the same frame.
  void _flush() {
    if (_disposed || _pending.isEmpty) return;
    for (final entry in _pending.entries) {
      final notifier = _quotes[entry.key]!;
      notifier.value = notifier.value.tick(entry.value);
    }
    _pending.clear();
    _batches.notify();
  }

  /// Test seam: flush synchronously instead of waiting for a frame.
  @visibleForTesting
  void flushNow() => _flush();

  /// Test seam: generate exactly one interval's worth of ticks.
  @visibleForTesting
  void generateNow() => _generate();
}

/// Exposes [ChangeNotifier.notifyListeners], which is protected, to the feed.
class _BatchNotifier extends ChangeNotifier {
  void notify() => notifyListeners();
}
