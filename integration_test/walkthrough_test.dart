import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:trading_app/features/watchlist/widgets/symbol_picker.dart';
import 'package:trading_app/main.dart' as app;

/// Drives the real app on a device through every feature while the live feed
/// keeps ticking underneath. Doubles as the script for the walkthrough
/// recording, which is why each step lingers.
///
/// Note the deliberate absence of `pumpAndSettle`: the feed requests a frame
/// on every flush, so the tree never goes quiet and `pumpAndSettle` would
/// simply time out. Everything waits by pumping real frames instead.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> hold(WidgetTester tester, [int ms = 1200]) async {
    final deadline = DateTime.now().add(Duration(milliseconds: ms));
    while (DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  /// Pumps until [finder] matches, so a step never races the device.
  Future<void> waitFor(WidgetTester tester, Finder finder, {int timeoutMs = 8000}) async {
    final deadline = DateTime.now().add(Duration(milliseconds: timeoutMs));
    while (DateTime.now().isBefore(deadline)) {
      if (finder.evaluate().isNotEmpty) return;
      await tester.pump(const Duration(milliseconds: 16));
    }
    throw TestFailure('timed out waiting for: $finder');
  }

  Future<void> tapAt(WidgetTester tester, Finder finder, {int after = 1200}) async {
    await waitFor(tester, finder);
    await tester.tap(finder.first);
    await hold(tester, after);
  }

  Future<void> tapText(WidgetTester tester, String text, {int after = 1200}) =>
      tapAt(tester, find.text(text), after: after);

  Future<void> openTab(WidgetTester tester, String label, {int after = 2500}) =>
      tapAt(tester, find.text(label).last, after: after);

  /// Places one order from the ticket that is already open.
  Future<void> submitOrder(WidgetTester tester, String quantity, {bool sell = false}) async {
    if (sell) await tapText(tester, 'SELL', after: 900);
    await waitFor(tester, find.byType(TextField));
    await tester.enterText(find.byType(TextField), quantity);
    await hold(tester, 1800);
    await tapAt(tester, find.byType(FilledButton).last, after: 2200);
    await waitFor(tester, find.text('Done'));
    await tapText(tester, 'Done', after: 1400);
  }

  /// Buys [quantity] of [symbol] starting from the watchlist.
  Future<void> buyFromWatchlist(WidgetTester tester, String symbol, String quantity) async {
    await tapText(tester, symbol, after: 1500);
    await submitOrder(tester, quantity);
  }

  Future<void> openSettings(WidgetTester tester) =>
      tapAt(tester, find.byTooltip('Feed settings'), after: 1600);

  testWidgets('walkthrough', (tester) async {
    app.main();
    await hold(tester, 3500);

    // ── Feature 1: watchlists ──────────────────────────────────────────────
    expect(find.text('Watchlists'), findsOneWidget);
    await hold(tester, 2000);

    // Add a stock. ITC is below the fold on a phone, so scroll to it.
    await tapAt(tester, find.byTooltip('Add stock'), after: 1600);
    await waitFor(tester, find.byType(SymbolPicker));
    await tester.scrollUntilVisible(
      find.text('Larsen & Toubro'),
      120,
      scrollable: find
          .descendant(of: find.byType(SymbolPicker), matching: find.byType(Scrollable))
          .first,
    );
    await hold(tester, 1400);
    await tapText(tester, 'ITC', after: 2000);

    // Drag the new row from the bottom up to the top.
    await tester.drag(find.byIcon(Icons.drag_handle).last, const Offset(0, -420));
    await hold(tester, 2200);

    // Swipe it away again. ITC's company name is also "ITC", so the row has
    // two matching Texts and the drag needs an unambiguous target.
    await tester.drag(find.text('ITC').first, const Offset(-420, 0));
    await hold(tester, 2200);

    // The same symbol in a second watchlist carries the same live price.
    await tapAt(tester, find.textContaining('Banking'), after: 2200);
    await tapAt(tester, find.textContaining('My Watchlist'), after: 1800);

    // ── Feature 3: the ticket, and enough fills to fill a portfolio ────────
    await buyFromWatchlist(tester, 'RELIANCE', '12');
    await buyFromWatchlist(tester, 'INFY', '30');
    await buyFromWatchlist(tester, 'SBIN', '60');
    await buyFromWatchlist(tester, 'HDFCBANK', '18');

    // ── Feature 4: holdings ───────────────────────────────────────────────
    await openTab(tester, 'Holdings', after: 4000);
    // Every sort, with time for the live P&L to move rows around.
    await tapText(tester, 'Symbol', after: 2600);
    await tapText(tester, 'Value', after: 2600);
    await tapText(tester, 'P&L', after: 3500);

    // Sell part of one position, then close another completely.
    await tapText(tester, 'INFY', after: 1600);
    await submitOrder(tester, '10', sell: true);
    await hold(tester, 2500);

    await tapText(tester, 'SBIN', after: 1600);
    await submitOrder(tester, '60', sell: true);
    await hold(tester, 3000);

    // ── Order history ─────────────────────────────────────────────────────
    await openTab(tester, 'Orders', after: 4500);

    // ── Feature 2: the live grid, then the stress rate ────────────────────
    await openTab(tester, 'Market', after: 3500);
    await openSettings(tester);
    await tapText(tester, '20/s · stress', after: 1600);
    await tester.pageBack();
    await hold(tester, 3500);
    await tester.drag(find.byType(GridView), const Offset(0, -220));
    await hold(tester, 3000);
    await tester.drag(find.byType(GridView), const Offset(0, 220));
    await hold(tester, 2000);

    // ── Appearance, shown across the whole app ────────────────────────────
    await openSettings(tester);
    await tapText(tester, 'Dark', after: 2200);
    await tester.pageBack();
    await hold(tester, 1500);

    // Tour every screen in the new theme.
    await openTab(tester, 'Watchlist', after: 2800);
    await openTab(tester, 'Holdings', after: 2800);
    await openTab(tester, 'Orders', after: 2800);
    await openTab(tester, 'Market', after: 2800);

    // And back again.
    await openSettings(tester);
    await tapText(tester, 'Light', after: 2200);
    await tester.pageBack();
    await hold(tester, 1500);
    await openTab(tester, 'Holdings', after: 2800);
    await openTab(tester, 'Watchlist', after: 2500);

    // Leave the feed and the appearance as the user found them.
    await openSettings(tester);
    await tapText(tester, 'System', after: 1500);
    await tapText(tester, '2/s', after: 1500);
    await tester.pageBack();
    await hold(tester, 2000);
  });
}
