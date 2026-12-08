import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:trading_app/core/app_theme.dart';
import 'package:trading_app/data/market/feed_settings.dart';
import 'package:trading_app/data/market/market_feed.dart';
import 'package:trading_app/data/storage/key_value_store.dart';
import 'package:trading_app/data/storage/portfolio_repository.dart';
import 'package:trading_app/data/storage/watchlist_repository.dart';
import 'package:trading_app/domain/portfolio_controller.dart';
import 'package:trading_app/domain/portfolio_live_view.dart';
import 'package:trading_app/domain/theme_controller.dart';
import 'package:trading_app/domain/watchlist_store.dart';
import 'package:trading_app/features/home/home_shell.dart';

import '../fakes/fake_market_feed.dart';

/// Wires the real screens to a hand-driven feed and in-memory storage.
class AppHarness {
  AppHarness({InMemoryStore? store}) : store = store ?? InMemoryStore() {
    watchlists = WatchlistStore(WatchlistRepository(this.store));
    portfolio = PortfolioController(PortfolioRepository(this.store));
    liveView = PortfolioLiveView(feed: feed, portfolio: portfolio);
    theme = ThemeController(this.store);
  }

  final InMemoryStore store;
  final FakeMarketFeed feed = FakeMarketFeed();
  late final WatchlistStore watchlists;
  late final PortfolioController portfolio;
  late final PortfolioLiveView liveView;
  late final ThemeController theme;

  Widget build({Widget home = const HomeShell()}) => MultiProvider(
    providers: [
      Provider<MarketFeed>.value(value: feed),
      ChangeNotifierProvider<FeedSettings>.value(value: feed.settings),
      ChangeNotifierProvider<WatchlistStore>.value(value: watchlists),
      ChangeNotifierProvider<PortfolioController>.value(value: portfolio),
      Provider<PortfolioLiveView>.value(value: liveView),
      ChangeNotifierProvider<ThemeController>.value(value: theme),
    ],
    // Mirrors app.dart: the MaterialApp rebuilds on an appearance change so
    // tests can flip the theme on a live tree.
    child: ListenableBuilder(
      listenable: theme,
      builder: (context, _) => MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: theme.mode,
        home: home,
      ),
    ),
  );

  void dispose() {
    theme.dispose();
    liveView.dispose();
    portfolio.dispose();
    watchlists.dispose();
  }
}

Future<AppHarness> pumpApp(WidgetTester tester, {InMemoryStore? store}) async {
  // A phone-sized surface (400 × 1000 logical). The default 800 × 600 test
  // view is shorter than any real device and would push buttons off screen.
  tester.view.physicalSize = const Size(1200, 3000);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  final harness = AppHarness(store: store);
  addTearDown(harness.dispose);
  await tester.pumpWidget(harness.build());
  await tester.pumpAndSettle();
  return harness;
}

/// Simulates a cold start over existing storage.
///
/// The placeholder pump matters: pumping a structurally identical tree would
/// let Flutter reuse the existing elements — including the Navigator and its
/// route stack — which is an app that never actually restarted.
Future<AppHarness> relaunchApp(WidgetTester tester, InMemoryStore store) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpAndSettle();
  return pumpApp(tester, store: store);
}

/// Switches bottom-navigation tab by label.
Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(NavigationDestination, label).last);
  await tester.pumpAndSettle();
}
