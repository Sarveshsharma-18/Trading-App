import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/money.dart';
import 'package:trading_app/data/models/order.dart';
import 'package:trading_app/data/storage/key_value_store.dart';
import 'package:trading_app/data/storage/portfolio_repository.dart';
import 'package:trading_app/domain/portfolio_controller.dart';
import 'package:trading_app/domain/portfolio_live_view.dart';

import 'fakes/fake_market_feed.dart';

void main() {
  late FakeMarketFeed feed;
  late PortfolioController portfolio;
  late PortfolioLiveView liveView;

  setUp(() {
    feed = FakeMarketFeed();
    portfolio = PortfolioController(PortfolioRepository(InMemoryStore()));
    liveView = PortfolioLiveView(feed: feed, portfolio: portfolio);
  });

  tearDown(() => liveView.dispose());

  void buy(String symbol, int qty, String price) => portfolio.submit(
    symbol: symbol,
    side: OrderSide.buy,
    quantityText: '$qty',
    fillPrice: Decimal.parse(price),
  );

  test('is empty with no positions', () {
    expect(liveView.summary.value, PortfolioSummary.empty);
    expect(liveView.sortedSymbols.value, isEmpty);
  });

  test('a new position appears immediately', () {
    buy('INFY', 10, '1600.00');
    expect(liveView.sortedSymbols.value, ['INFY']);
    expect(liveView.summary.value.invested, Decimal.parse('16000.00'));
  });

  test('the summary is exactly the sum of the rows', () {
    buy('INFY', 3, '1642.85');
    buy('ITC', 7, '438.63');
    buy('SBIN', 11, '812.47');
    feed.setPrices({'INFY': '1651.05', 'ITC': '437.19', 'SBIN': '830.33'});

    final holdings = portfolio.holdings.values;
    var invested = zero;
    var current = zero;
    for (final holding in holdings) {
      invested += holding.invested;
      current += holding.currentValue(feed.quoteOf(holding.symbol).ltp);
    }

    final summary = liveView.summary.value;
    expect(summary.invested, invested);
    expect(summary.currentValue, current);
    expect(summary.pnl, current - invested);
    expect(summary.pnlPercent, percentOf(current - invested, invested));
  });

  test('P&L tracks price moves', () {
    buy('INFY', 10, '1600.00');
    feed.setPrices({'INFY': '1650.00'});
    expect(liveView.summary.value.pnl, Decimal.parse('500.00'));

    feed.setPrices({'INFY': '1550.00'});
    expect(liveView.summary.value.pnl, Decimal.parse('-500.00'));
  });

  test('a row crossing from loss to gain reorders the list', () {
    buy('INFY', 10, '1600.00');
    buy('ITC', 10, '440.00');
    feed.setPrices({'INFY': '1590.00', 'ITC': '450.00'});

    // ITC +100, INFY −100.
    expect(liveView.sortedSymbols.value, ['ITC', 'INFY']);

    feed.setPrices({'INFY': '1650.00'});
    // INFY +500 now leads.
    expect(liveView.sortedSymbols.value, ['INFY', 'ITC']);
  });

  test('sorts by symbol and by current value, and flips on reselect', () {
    buy('INFY', 1, '1600.00');
    buy('ITC', 100, '440.00');

    liveView.applySort(HoldingSort.symbol);
    expect(liveView.sortedSymbols.value, ['INFY', 'ITC']);
    liveView.applySort(HoldingSort.symbol);
    expect(liveView.sortedSymbols.value, ['ITC', 'INFY']);

    liveView.applySort(HoldingSort.currentValue);
    // ITC 44,000 vs INFY 1,600.
    expect(liveView.sortedSymbols.value, ['ITC', 'INFY']);
  });

  test('publishes only when a value actually changes', () {
    buy('INFY', 10, '1600.00');
    feed.setPrices({'INFY': '1620.00'});

    var summaryUpdates = 0;
    var orderUpdates = 0;
    liveView.summary.addListener(() => summaryUpdates++);
    liveView.sortedSymbols.addListener(() => orderUpdates++);

    // A batch that leaves the price where it was must not wake the header.
    feed.setPrices({'INFY': '1620.00'});
    expect(summaryUpdates, 0);

    feed.setPrices({'INFY': '1621.00'});
    expect(summaryUpdates, 1);
    // The order of a single-row list cannot change, so the list is untouched.
    expect(orderUpdates, 0);
  });

  test('a closed position leaves the list', () {
    buy('INFY', 5, '1600.00');
    portfolio.submit(
      symbol: 'INFY',
      side: OrderSide.sell,
      quantityText: '5',
      fillPrice: Decimal.parse('1610.00'),
    );

    expect(liveView.sortedSymbols.value, isEmpty);
    expect(liveView.summary.value, PortfolioSummary.empty);
  });
}
