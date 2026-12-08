import 'dart:math';

import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/frame_scheduler.dart';
import 'package:trading_app/data/market/feed_settings.dart';
import 'package:trading_app/data/market/mock_market_feed.dart';
import 'package:trading_app/data/models/quote.dart';

void main() {
  MockMarketFeed buildFeed({double rate = 2, Map<String, Decimal> restored = const {}}) =>
      MockMarketFeed(
        settings: FeedSettings(ticksPerSecondPerSymbol: rate),
        scheduler: ImmediateFrameScheduler(),
        restoredPrices: restored,
        random: Random(42),
      );

  test('opens every symbol at its previous close', () {
    final feed = buildFeed();
    addTearDown(feed.dispose);

    for (final stock in feed.universe) {
      final quote = feed.quoteOf(stock.symbol);
      expect(quote.ltp, stock.previousClose);
      expect(quote.change, Decimal.zero);
      expect(quote.direction, TickDirection.flat);
    }
  });

  test('restores persisted prices so a restart is continuous', () {
    final feed = buildFeed(restored: {'TCS': Decimal.parse('3901.15')});
    addTearDown(feed.dispose);

    final quote = feed.quoteOf('TCS');
    expect(quote.ltp, Decimal.parse('3901.15'));
    // Change is still measured against the previous close, not the restored
    // price, so the day's move survives the restart too.
    expect(quote.change, Decimal.parse('3901.15') - quote.previousClose);
  });

  test('prices stay exact to the paise', () {
    final feed = buildFeed(rate: 20);
    addTearDown(feed.dispose);

    for (var i = 0; i < 200; i++) {
      feed.generateNow();
    }
    for (final stock in feed.universe) {
      expect(feed.quoteOf(stock.symbol).ltp.scale, lessThanOrEqualTo(2));
    }
  });

  test('generates the configured rate', () {
    final feed = buildFeed(rate: 5);
    addTearDown(feed.dispose);

    // 20 wake-ups of 50 ms is one second: 5 ticks/sec × 10 symbols = 50.
    for (var i = 0; i < 20; i++) {
      feed.generateNow();
    }
    expect(feed.generatedTicks, 50);
  });

  test('a paused feed generates nothing', () {
    final feed = buildFeed();
    addTearDown(feed.dispose);

    feed.settings.paused = true;
    for (var i = 0; i < 20; i++) {
      feed.generateNow();
    }
    expect(feed.generatedTicks, 0);
  });

  test('coalesces a burst into one notification per symbol per frame', () {
    // The load case: 20 ticks/sec/symbol is 200 ticks/sec overall.
    final feed = MockMarketFeed(
      settings: FeedSettings(ticksPerSecondPerSymbol: 20),
      // A scheduler that never fires, so ticks pile up in the pending buffer
      // exactly as they would between two frames.
      scheduler: _ManualScheduler(),
      random: Random(7),
    );
    addTearDown(feed.dispose);

    var notifications = 0;
    for (final stock in feed.universe) {
      feed.listenableOf(stock.symbol).addListener(() => notifications++);
    }

    // Ten wake-ups' worth of generation: 100 ticks buffered.
    for (var i = 0; i < 10; i++) {
      feed.generateNow();
    }
    expect(feed.generatedTicks, 100);
    expect(notifications, 0, reason: 'nothing is published before the frame');

    feed.flushNow();
    expect(
      notifications,
      lessThanOrEqualTo(feed.universe.length),
      reason: '100 ticks must collapse into at most one rebuild per symbol',
    );
  });

  test('intra-frame ticks chain, so the published price reflects them all', () {
    final feed = MockMarketFeed(
      settings: FeedSettings(ticksPerSecondPerSymbol: 20),
      scheduler: _ManualScheduler(),
      random: Random(3),
    );
    addTearDown(feed.dispose);

    final before = feed.quoteOf('SBIN').ltp;
    for (var i = 0; i < 40; i++) {
      feed.generateNow();
    }
    feed.flushNow();

    // With 400 ticks buffered, SBIN cannot plausibly land back on its exact
    // opening price — which it would if each tick overwrote the last instead
    // of building on it.
    expect(feed.quoteOf('SBIN').ltp, isNot(before));
    expect(feed.quoteOf('SBIN').sequence, 1, reason: 'one publish per flush');
  });

  test('the direction of a publish is measured against the last shown price', () {
    final feed = buildFeed(rate: 5);
    addTearDown(feed.dispose);

    for (var i = 0; i < 40; i++) {
      feed.generateNow();
    }
    for (final stock in feed.universe) {
      final quote = feed.quoteOf(stock.symbol);
      if (quote.sequence == 0) continue;
      final expected = quote.ltp > quote.previousLtp
          ? TickDirection.up
          : quote.ltp < quote.previousLtp
          ? TickDirection.down
          : TickDirection.flat;
      expect(quote.direction, expected);
    }
  });

  test('mean reversion keeps a long walk near the previous close', () {
    final feed = buildFeed(rate: 20);
    addTearDown(feed.dispose);

    // Roughly an hour of trading at the stress rate.
    for (var i = 0; i < 20 * 60 * 60; i++) {
      feed.generateNow();
    }
    for (final stock in feed.universe) {
      final drift = (feed.quoteOf(stock.symbol).ltp - stock.previousClose).abs();
      final limit = stock.previousClose * Decimal.parse('0.35');
      expect(drift, lessThan(limit), reason: '${stock.symbol} wandered too far');
    }
  });

  test('rejects a symbol outside the universe', () {
    final feed = buildFeed();
    addTearDown(feed.dispose);
    expect(() => feed.quoteOf('NOTREAL'), throwsArgumentError);
  });
}

/// Collects flush requests without running them, standing in for the gap
/// between two frames.
class _ManualScheduler implements FrameScheduler {
  @override
  void scheduleFlush(void Function() callback) {}
}
