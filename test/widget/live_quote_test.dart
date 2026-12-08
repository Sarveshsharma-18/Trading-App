import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:trading_app/core/app_theme.dart';
import 'package:trading_app/data/market/market_feed.dart';
import 'package:trading_app/widgets/live_quote.dart';

import '../fakes/fake_market_feed.dart';

void main() {
  late FakeMarketFeed feed;
  final builds = <String, int>{};

  setUp(() {
    feed = FakeMarketFeed();
    builds.clear();
  });

  Future<void> pumpTwoCells(WidgetTester tester) {
    return tester.pumpWidget(
      Provider<MarketFeed>.value(
        value: feed,
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: Column(
            children: [
              for (final symbol in ['INFY', 'TCS'])
                LiveQuote(
                  symbol: symbol,
                  builder: (context, quote) {
                    builds[symbol] = (builds[symbol] ?? 0) + 1;
                    return PriceFlash(quote: quote, child: Text('$symbol ${quote.ltp}'));
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  testWidgets('a tick rebuilds only the cell bound to that symbol', (tester) async {
    await pumpTwoCells(tester);
    expect(builds, {'INFY': 1, 'TCS': 1});

    feed.setPrices({'INFY': '1650.00'});
    await tester.pump();

    expect(builds['INFY'], 2);
    expect(builds['TCS'], 1, reason: 'an unrelated symbol must not be rebuilt');

    feed.setPrices({'TCS': '3900.00'});
    await tester.pump();
    expect(builds, {'INFY': 2, 'TCS': 2});
  });

  testWidgets('an up tick and a down tick flash different colours', (tester) async {
    await pumpTwoCells(tester);

    Color? flashColour() {
      final box = tester.widget<DecoratedBox>(
        find
            .descendant(of: find.byType(PriceFlash).first, matching: find.byType(DecoratedBox))
            .first,
      );
      return (box.decoration as BoxDecoration).color;
    }

    feed.setPrices({'INFY': '1700.00'});
    await tester.pump();
    // Sampled mid-fade, while the tint is still visible.
    await tester.pump(const Duration(milliseconds: 100));
    final up = flashColour()!;
    expect(up.g, greaterThan(up.r), reason: 'a rise flashes green');

    await tester.pumpAndSettle();

    feed.setPrices({'INFY': '1600.00'});
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final down = flashColour()!;
    expect(down.r, greaterThan(down.g), reason: 'a fall flashes red');
  });

  testWidgets('the flash fades back to transparent', (tester) async {
    await pumpTwoCells(tester);
    feed.setPrices({'INFY': '1700.00'});
    await tester.pumpAndSettle();

    final box = tester.widget<DecoratedBox>(
      find
          .descendant(of: find.byType(PriceFlash).first, matching: find.byType(DecoratedBox))
          .first,
    );
    expect((box.decoration as BoxDecoration).color!.a, 0);
  });

  testWidgets('a repeated price still flashes', (tester) async {
    await pumpTwoCells(tester);

    feed.setPrices({'INFY': '1700.00'});
    await tester.pumpAndSettle();
    // The same price arriving again is a genuine tick, not a no-op: the feed
    // bumps the sequence, and the cell must acknowledge it.
    feed.setPrices({'INFY': '1700.00'});
    await tester.pump();

    expect(builds['INFY'], 3);
  });

  test('each theme colours a gain green and a loss red', () {
    for (final colors in [AppColors.dark, AppColors.light]) {
      expect(colors.forSign(1), colors.up);
      expect(colors.forSign(-1), colors.down);
      expect(colors.forSign(0), isNot(colors.up));
    }
  });

  test('the light palette darkens the gain/loss pair for contrast', () {
    // The neon green that reads on near-black fails contrast on white, so the
    // two palettes must not share those colours.
    expect(AppColors.light.up, isNot(AppColors.dark.up));
    expect(
      ThemeData.estimateBrightnessForColor(AppColors.light.up),
      Brightness.dark,
      reason: 'light-mode green must be dark enough to carry white text',
    );
  });
}
