import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/app_theme.dart';
import 'data/market/market_feed.dart';
import 'data/market/mock_market_feed.dart';
import 'data/market/feed_settings.dart';
import 'data/storage/key_value_store.dart';
import 'data/storage/portfolio_repository.dart';
import 'data/storage/watchlist_repository.dart';
import 'domain/portfolio_controller.dart';
import 'domain/portfolio_live_view.dart';
import 'domain/theme_controller.dart';
import 'domain/watchlist_store.dart';
import 'features/home/home_shell.dart';

/// Composition root.
///
/// Every dependency is built here and injected; nothing in the app reaches for
/// a singleton. In particular the feed is created exactly once and provided to
/// the whole tree, which is what makes it the single source of price data.
class TradingApp extends StatefulWidget {
  const TradingApp({super.key, required this.store});

  final KeyValueStore store;

  @override
  State<TradingApp> createState() => _TradingAppState();
}

class _TradingAppState extends State<TradingApp> with WidgetsBindingObserver {
  late final PriceSnapshotRepository _priceRepository;
  late final MockMarketFeed _feed;
  late final WatchlistStore _watchlists;
  late final PortfolioController _portfolio;
  late final PortfolioLiveView _liveView;
  late final ThemeController _theme;
  Timer? _snapshotTimer;

  @override
  void initState() {
    super.initState();
    _priceRepository = PriceSnapshotRepository(widget.store);
    _feed = MockMarketFeed(restoredPrices: _priceRepository.load())..start();
    _watchlists = WatchlistStore(WatchlistRepository(widget.store));
    _portfolio = PortfolioController(PortfolioRepository(widget.store));
    _liveView = PortfolioLiveView(feed: _feed, portfolio: _portfolio);
    _theme = ThemeController(widget.store);

    // The tape is checkpointed periodically as well as on backgrounding, so a
    // hard kill loses at most a few seconds of price history.
    _snapshotTimer = Timer.periodic(const Duration(seconds: 20), (_) => _savePrices());
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _feed.start();
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        // Nothing can see the prices while the app is backgrounded, so stop
        // burning cycles generating them.
        _feed.stop();
        _savePrices();
      case AppLifecycleState.inactive:
        break;
    }
  }

  void _savePrices() => _priceRepository.save(_feed.priceSnapshot());

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _snapshotTimer?.cancel();
    _liveView.dispose();
    _theme.dispose();
    _portfolio.dispose();
    _watchlists.dispose();
    _feed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<MarketFeed>.value(value: _feed),
        ChangeNotifierProvider<FeedSettings>.value(value: _feed.settings),
        ChangeNotifierProvider<WatchlistStore>.value(value: _watchlists),
        ChangeNotifierProvider<PortfolioController>.value(value: _portfolio),
        Provider<PortfolioLiveView>.value(value: _liveView),
        ChangeNotifierProvider<ThemeController>.value(value: _theme),
      ],
      // Only the MaterialApp is rebuilt when the appearance changes; the
      // controllers above it are untouched, so switching theme cannot disturb
      // the feed or lose any state.
      child: Consumer<ThemeController>(
        builder: (context, theme, _) => MaterialApp(
          title: 'Trading App',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: theme.mode,
          home: const HomeShell(),
        ),
      ),
    );
  }
}
