import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/features/holdings/holdings_screen.dart';
import 'package:trading_app/features/ticket/order_confirmation_screen.dart';

import 'harness.dart';

void main() {
  Future<void> openTicket(WidgetTester tester, String symbol) async {
    await tester.tap(find.text(symbol));
    await tester.pumpAndSettle();
  }

  Future<void> enterQuantity(WidgetTester tester, String quantity) async {
    await tester.enterText(find.byType(TextField), quantity);
    await tester.pumpAndSettle();
  }

  testWidgets('the ticket follows the LTP while it is open', (tester) async {
    final harness = await pumpApp(tester);
    await openTicket(tester, 'INFY');
    await enterQuantity(tester, '10');

    harness.feed.setPrices({'INFY': '1650.00'});
    await tester.pump();

    expect(find.text('₹1,650.00'), findsOneWidget, reason: 'LTP');
    // 10 × 1650 — the projected order value moves with the price.
    expect(find.text('₹16,500.00'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'BUY 10 INFY · ₹16,500.00'), findsOneWidget);

    harness.feed.setPrices({'INFY': '1600.00'});
    await tester.pump();
    expect(find.text('₹16,000.00'), findsOneWidget);
  });

  testWidgets('an unaffordable order is blocked with an explanation', (tester) async {
    final harness = await pumpApp(tester);
    harness.feed.setPrices({'INFY': '1600.00'});
    await tester.pump();

    await openTicket(tester, 'INFY');
    await enterQuantity(tester, '1000');

    expect(find.textContaining('exceeds your balance'), findsOneWidget);
    final button = tester.widget<FilledButton>(find.byType(FilledButton).last);
    expect(button.onPressed, isNull, reason: 'submit is disabled');

    // The wallet is untouched.
    expect(harness.portfolio.walletBalance, Decimal.parse('1000000.00'));
  });

  testWidgets('zero quantity is rejected', (tester) async {
    await pumpApp(tester);
    await openTicket(tester, 'INFY');
    await enterQuantity(tester, '0');

    expect(find.text('Quantity must be greater than 0'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton).last).onPressed, isNull);
  });

  testWidgets('fractional input never reaches the field', (tester) async {
    await pumpApp(tester);
    await openTicket(tester, 'INFY');
    await enterQuantity(tester, '2.5');

    // The digits-only formatter strips the separator before validation.
    expect(find.widgetWithText(TextField, '25'), findsOneWidget);
  });

  testWidgets('a buy fills, debits the wallet and creates a holding', (tester) async {
    final harness = await pumpApp(tester);
    harness.feed.setPrices({'INFY': '1600.00'});
    await tester.pump();

    await openTicket(tester, 'INFY');
    await enterQuantity(tester, '10');
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();

    expect(find.byType(OrderConfirmationScreen), findsOneWidget);
    expect(find.text('BUY order filled'), findsOneWidget);
    expect(find.text('10 × INFY @ ₹1,600.00'), findsOneWidget);

    expect(harness.portfolio.walletBalance, Decimal.parse('984000.00'));
    final holding = harness.portfolio.holdingOf('INFY')!;
    expect(holding.quantity, 10);
    expect(holding.avgCost, Decimal.parse('1600.00'));

    // Done returns to the shell, where the position is now visible.
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await openTab(tester, 'Holdings');
    expect(find.byType(HoldingsScreen), findsOneWidget);
    expect(find.text('10 qty · avg 1,600.00'), findsOneWidget);
  });

  testWidgets('an order fills at the price at submission, not at open', (tester) async {
    final harness = await pumpApp(tester);
    harness.feed.setPrices({'INFY': '1600.00'});
    await tester.pump();
    await openTicket(tester, 'INFY');
    await enterQuantity(tester, '10');

    // The price moves between the last keystroke and the tap.
    harness.feed.setPrices({'INFY': '1612.34'});
    await tester.pump();
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();

    expect(harness.portfolio.orders.single.price, Decimal.parse('1612.34'));
    expect(harness.portfolio.walletBalance, Decimal.parse('983876.60'));
  });

  testWidgets('holdings show live P&L and an aggregate that matches', (tester) async {
    final harness = await pumpApp(tester);
    harness.feed.setPrices({'INFY': '1600.00'});
    await tester.pump();
    await openTicket(tester, 'INFY');
    await enterQuantity(tester, '10');
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await openTab(tester, 'Holdings');

    harness.feed.setPrices({'INFY': '1650.00'});
    await tester.pump();

    // One position, so the row's P&L and the total are the same number and
    // both must be on screen.
    expect(find.text('+₹500.00'), findsNWidgets(2));
    expect(find.text('+3.13%'), findsNWidgets(2));

    harness.feed.setPrices({'INFY': '1550.00'});
    await tester.pump();
    expect(find.text('-₹500.00'), findsNWidgets(2));
  });

  testWidgets('selling out removes the holding and shows the empty state', (tester) async {
    final harness = await pumpApp(tester);
    harness.feed.setPrices({'SBIN': '440.00'});
    await tester.pump();

    await openTicket(tester, 'SBIN');
    await enterQuantity(tester, '5');
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    await openTab(tester, 'Holdings');
    await tester.tap(find.text('SBIN'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('SELL'));
    await tester.pumpAndSettle();
    await enterQuantity(tester, '5');
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(harness.portfolio.holdingOf('SBIN'), isNull);
    expect(find.text('No holdings yet'), findsOneWidget);
  });

  testWidgets('over-selling is blocked', (tester) async {
    final harness = await pumpApp(tester);
    harness.feed.setPrices({'SBIN': '440.00'});
    await tester.pump();

    await openTicket(tester, 'SBIN');
    await enterQuantity(tester, '5');
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    await openTicket(tester, 'SBIN');
    await tester.tap(find.text('SELL'));
    await tester.pumpAndSettle();
    await enterQuantity(tester, '6');

    expect(find.textContaining('You hold only 5'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton).last).onPressed, isNull);
  });

  testWidgets('state survives a restart', (tester) async {
    final harness = await pumpApp(tester);
    harness.feed.setPrices({'INFY': '1600.00'});
    await tester.pump();
    await openTicket(tester, 'INFY');
    await enterQuantity(tester, '3');
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();

    // Rebuild the whole app over the same storage: a relaunch.
    final relaunched = await relaunchApp(tester, harness.store);
    await openTab(tester, 'Holdings');

    expect(relaunched.portfolio.holdingOf('INFY')!.quantity, 3);
    expect(relaunched.portfolio.walletBalance, Decimal.parse('995200.00'));
    expect(find.text('3 qty · avg 1,600.00'), findsOneWidget);

    await openTab(tester, 'Orders');
    expect(find.text('INFY'), findsOneWidget);
  });
}
