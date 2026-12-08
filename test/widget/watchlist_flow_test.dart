import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/features/ticket/order_ticket_screen.dart';
import 'package:trading_app/widgets/quote_row.dart';

import 'harness.dart';

void main() {
  testWidgets('shows the saved watchlist with live prices', (tester) async {
    final harness = await pumpApp(tester);
    harness.feed.setPrices({'RELIANCE': '2950.00'});
    await tester.pump();

    expect(find.text('RELIANCE'), findsOneWidget);
    expect(find.text('₹2,950.00'), findsOneWidget);
  });

  testWidgets('a price binding follows its symbol through a reorder', (tester) async {
    final harness = await pumpApp(tester);
    harness.feed.setPrices({'RELIANCE': '2950.00', 'TCS': '3900.00'});
    await tester.pump();

    // RELIANCE is first, TCS second.
    final before = tester.getTopLeft(find.text('RELIANCE')).dy;
    expect(before, lessThan(tester.getTopLeft(find.text('TCS')).dy));

    harness.watchlists.reorder(harness.watchlists.selectedId, 0, 2);
    await tester.pumpAndSettle();

    // TCS now leads, and each row still carries its own price.
    expect(tester.getTopLeft(find.text('TCS')).dy, lessThan(tester.getTopLeft(find.text('RELIANCE')).dy));

    harness.feed.setPrices({'RELIANCE': '2960.00'});
    await tester.pump();
    expect(find.text('₹2,960.00'), findsOneWidget);
    expect(find.text('₹3,900.00'), findsOneWidget, reason: 'TCS was not given RELIANCE\'s tick');
  });

  testWidgets('a removed stock disappears and stops updating', (tester) async {
    final harness = await pumpApp(tester);
    expect(find.text('INFY'), findsOneWidget);

    harness.watchlists.removeSymbol(harness.watchlists.selectedId, 'INFY');
    await tester.pumpAndSettle();

    expect(find.text('INFY'), findsNothing);
    harness.feed.setPrices({'INFY': '1700.00'});
    await tester.pump();
    expect(find.text('₹1,700.00'), findsNothing);
  });

  testWidgets('the same stock in two watchlists shows the same price', (tester) async {
    final harness = await pumpApp(tester);
    harness.feed.setPrices({'SBIN': '820.15'});
    await tester.pump();

    // 'My Watchlist' holds SBIN.
    expect(find.text('₹820.15'), findsOneWidget);

    // 'Banking' holds it too.
    harness.watchlists.select('banking');
    await tester.pumpAndSettle();
    expect(find.text('SBIN'), findsOneWidget);
    expect(find.text('₹820.15'), findsOneWidget);
  });

  testWidgets('an empty watchlist shows an empty state', (tester) async {
    final harness = await pumpApp(tester);
    final id = harness.watchlists.create('Empty').id;
    harness.watchlists.select(id);
    await tester.pumpAndSettle();

    expect(find.text('No stocks in this watchlist'), findsOneWidget);
    expect(find.byType(QuoteRow), findsNothing);
  });

  testWidgets('tapping a row opens the ticket pre-filled with that stock', (tester) async {
    final harness = await pumpApp(tester);
    harness.feed.setPrices({'TCS': '3888.80'});
    await tester.pump();

    await tester.tap(find.text('TCS'));
    await tester.pumpAndSettle();

    expect(find.byType(OrderTicketScreen), findsOneWidget);
    final ticket = tester.widget<OrderTicketScreen>(find.byType(OrderTicketScreen));
    expect(ticket.symbol, 'TCS');
    // The ticket opens on the same live price the row was showing: as the
    // LTP, and again as the projected value of the default 1-share order.
    expect(find.text('₹3,888.80'), findsNWidgets(2));
    expect(find.widgetWithText(FilledButton, 'BUY 1 TCS · ₹3,888.80'), findsOneWidget);
  });
}
