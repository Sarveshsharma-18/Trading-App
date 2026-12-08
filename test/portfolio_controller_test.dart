import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/data/models/order.dart';
import 'package:trading_app/data/storage/key_value_store.dart';
import 'package:trading_app/data/storage/portfolio_repository.dart';
import 'package:trading_app/domain/portfolio_controller.dart';

void main() {
  late InMemoryStore store;
  late PortfolioController portfolio;

  setUp(() {
    store = InMemoryStore();
    portfolio = PortfolioController(PortfolioRepository(store));
  });

  OrderOutcome buy(String qty, String price) => portfolio.submit(
    symbol: 'INFY',
    side: OrderSide.buy,
    quantityText: qty,
    fillPrice: Decimal.parse(price),
  );

  OrderOutcome sell(String qty, String price) => portfolio.submit(
    symbol: 'INFY',
    side: OrderSide.sell,
    quantityText: qty,
    fillPrice: Decimal.parse(price),
  );

  test('starts with the opening balance and no positions', () {
    expect(portfolio.walletBalance, PortfolioRepository.openingBalance);
    expect(portfolio.hasHoldings, isFalse);
  });

  test('a buy debits the wallet and creates a holding', () {
    buy('10', '1642.85');

    expect(portfolio.walletBalance, Decimal.parse('983571.50'));
    final holding = portfolio.holdingOf('INFY')!;
    expect(holding.quantity, 10);
    expect(holding.avgCost, Decimal.parse('1642.85'));
    expect(holding.invested, Decimal.parse('16428.50'));
  });

  test('a second buy averages the cost exactly', () {
    buy('10', '1000.00');
    buy('30', '1200.00');

    final holding = portfolio.holdingOf('INFY')!;
    expect(holding.quantity, 40);
    // (10 × 1000 + 30 × 1200) / 40 = 1150 exactly.
    expect(holding.avgCost, Decimal.parse('1150'));
    expect(holding.invested, Decimal.parse('46000.00'));
  });

  test('averaging a price that does not divide evenly keeps extra precision', () {
    buy('1', '100.00');
    buy('2', '100.01');

    // 300.02 / 3 = 100.006666… — kept to four places rather than rounded to
    // paise, so a later buy still averages from an accurate base.
    expect(portfolio.holdingOf('INFY')!.avgCost, Decimal.parse('100.0067'));
  });

  test('a sell credits the wallet, keeps avg cost and reduces quantity', () {
    buy('10', '1000.00');
    sell('4', '1100.00');

    expect(portfolio.holdingOf('INFY')!.quantity, 6);
    expect(portfolio.holdingOf('INFY')!.avgCost, Decimal.parse('1000.00'));
    // 1,000,000 − 10,000 + 4,400
    expect(portfolio.walletBalance, Decimal.parse('994400.00'));
  });

  test('selling the whole position removes the holding', () {
    buy('5', '500.00');
    sell('5', '520.00');

    expect(portfolio.holdingOf('INFY'), isNull);
    expect(portfolio.hasHoldings, isFalse);
    expect(portfolio.walletBalance, Decimal.parse('1000100.00'));
  });

  test('rejects an order it cannot fund and leaves state untouched', () {
    final outcome = buy('1000', '2000.00');

    expect(outcome.isFilled, isFalse);
    expect(outcome.rejectionReason, contains('exceeds your balance'));
    expect(portfolio.walletBalance, PortfolioRepository.openingBalance);
    expect(portfolio.hasHoldings, isFalse);
    expect(portfolio.orders, isEmpty);
  });

  test('rejects an oversized sell and leaves state untouched', () {
    buy('5', '100.00');
    final outcome = sell('6', '100.00');

    expect(outcome.isFilled, isFalse);
    expect(portfolio.holdingOf('INFY')!.quantity, 5);
    expect(portfolio.orders.length, 1);
  });

  test('records order history newest first', () {
    buy('1', '100.00');
    buy('2', '101.00');

    expect(portfolio.orders.first.quantity, 2);
    expect(portfolio.orders.last.quantity, 1);
  });

  test('wallet, holdings and orders survive a restart', () {
    buy('7', '1234.56');
    sell('2', '1300.00');

    // A new controller over the same storage is exactly what a relaunch does.
    final reloaded = PortfolioController(PortfolioRepository(store));

    expect(reloaded.walletBalance, portfolio.walletBalance);
    expect(reloaded.holdingOf('INFY')!.quantity, 5);
    expect(reloaded.holdingOf('INFY')!.avgCost, Decimal.parse('1234.56'));
    expect(reloaded.orders.length, 2);
  });

  test('corrupt stored state falls back to a fresh account', () {
    store.write('holdings.v1', ['not a holding']);
    final reloaded = PortfolioController(PortfolioRepository(store));
    expect(reloaded.hasHoldings, isFalse);
  });
}
