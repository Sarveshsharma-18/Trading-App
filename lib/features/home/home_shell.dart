import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../holdings/holdings_screen.dart';
import '../market/market_screen.dart';
import '../orders/orders_screen.dart';
import '../watchlist/watchlist_screen.dart';

/// Bottom-tab shell.
///
/// The four screens live in an [IndexedStack] so they keep their scroll
/// position and state across tab switches. They stay subscribed to the feed
/// while off-screen, which is why prices are already current — never stale —
/// the moment the user comes back to a tab.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const List<Widget> _screens = [
    WatchlistScreen(),
    MarketScreen(),
    HoldingsScreen(),
    OrdersScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _screens),
      // The bar is a white surface on a near-white page in light mode, so it
      // needs an edge to sit on; in dark mode the same line reads as a subtle
      // highlight.
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.of(context).border)),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (index) => setState(() => _index = index),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.list_alt_outlined),
              selectedIcon: Icon(Icons.list_alt),
              label: 'Watchlist',
            ),
            NavigationDestination(
              icon: Icon(Icons.show_chart_outlined),
              selectedIcon: Icon(Icons.show_chart),
              label: 'Market',
            ),
            NavigationDestination(
              icon: Icon(Icons.pie_chart_outline),
              selectedIcon: Icon(Icons.pie_chart),
              label: 'Holdings',
            ),
            NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long),
              label: 'Orders',
            ),
          ],
        ),
      ),
    );
  }
}
