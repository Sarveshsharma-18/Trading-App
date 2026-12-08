import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/app_theme.dart';
import 'package:trading_app/features/settings/feed_settings_screen.dart';

import 'harness.dart';

void main() {
  /// Reads the palette the tree is currently rendering with.
  AppColors paletteOf(WidgetTester tester) =>
      AppColors.of(tester.element(find.byType(Scaffold).first));

  testWidgets('every screen renders in light mode without an exception', (tester) async {
    final harness = await pumpApp(tester);
    harness.theme.mode = ThemeMode.light;
    await tester.pumpAndSettle();

    expect(paletteOf(tester).strong, AppColors.light.strong);

    for (final tab in ['Market', 'Holdings', 'Orders', 'Watchlist']) {
      await openTab(tester, tab);
      expect(tester.takeException(), isNull, reason: '$tab in light mode');
    }

    // And the ticket, which has the densest layout of the four.
    await tester.tap(find.text('RELIANCE'));
    await tester.pumpAndSettle();
    expect(find.text('Order value'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('switching appearance keeps prices and state alive', (tester) async {
    final harness = await pumpApp(tester);
    harness.feed.setPrices({'RELIANCE': '2950.00'});
    await tester.pump();
    expect(find.text('₹2,950.00'), findsOneWidget);

    harness.theme.mode = ThemeMode.light;
    await tester.pumpAndSettle();

    // The feed lives above the MaterialApp, so re-theming cannot restart it.
    expect(find.text('₹2,950.00'), findsOneWidget);
    harness.feed.setPrices({'RELIANCE': '2960.00'});
    await tester.pump();
    expect(find.text('₹2,960.00'), findsOneWidget);
  });

  testWidgets('the settings picker changes and persists the appearance', (tester) async {
    final harness = await pumpApp(tester);
    await tester.tap(find.byTooltip('Feed settings'));
    await tester.pumpAndSettle();
    expect(find.byType(FeedSettingsScreen), findsOneWidget);

    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();

    expect(harness.theme.mode, ThemeMode.light);
    expect(paletteOf(tester).strong, AppColors.light.strong);

    // Reopening the app picks the choice back up.
    final relaunched = await relaunchApp(tester, harness.store);
    expect(relaunched.theme.mode, ThemeMode.light);
    expect(paletteOf(tester).strong, AppColors.light.strong);
  });
}
