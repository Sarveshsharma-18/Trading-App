import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/money.dart';
import '../../data/market/feed_settings.dart';
import '../../data/market/market_feed.dart';
import '../../data/models/quote.dart';
import '../../data/models/stock.dart';
import '../../widgets/live_quote.dart';
import '../settings/feed_settings_screen.dart';
import '../ticket/order_ticket_screen.dart';

/// Live market overview for all 10 stocks.
///
/// Laid out as a grid of tiles: the whole universe fits without scrolling on
/// most phones, which makes it easy to see that ticks land on individual
/// cells rather than redrawing the screen.
class MarketScreen extends StatelessWidget {
  const MarketScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final universe = context.read<MarketFeed>().universe;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Market'),
        actions: [
          IconButton(
            tooltip: 'Feed settings',
            icon: const Icon(Icons.tune),
            onPressed: () => Navigator.of(context).push(FeedSettingsScreen.route()),
          ),
        ],
        bottom: const PreferredSize(preferredSize: Size.fromHeight(28), child: _FeedStatusBar()),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) => GridView.builder(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 240,
            // Tall enough for symbol, name, LTP and the change line at the
            // default text scale; the tile is fixed-height so the grid can
            // lay out without measuring every child.
            mainAxisExtent: 132,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
          ),
          itemCount: universe.length,
          itemBuilder: (context, index) => _MarketTile(stock: universe[index]),
        ),
      ),
    );
  }
}

/// Shows the configured rate so the stress setting is visible while testing.
class _FeedStatusBar extends StatelessWidget {
  const _FeedStatusBar();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final settings = context.watch<FeedSettings>();
    final count = context.read<MarketFeed>().universe.length;
    final total = settings.totalTicksPerSecond(count);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        children: [
          Icon(
            settings.paused ? Icons.pause_circle_outline : Icons.circle,
            size: settings.paused ? 14 : 8,
            color: settings.paused ? Colors.orangeAccent : colors.up,
          ),
          const SizedBox(width: 8),
          // The status text grows with the tick rate ("200 ticks/sec"), so it
          // has to be free to ellipsize on a narrow phone.
          Expanded(
            child: Text(
              settings.paused
                  ? 'Feed paused'
                  : 'Live · ${total.toStringAsFixed(0)} ticks/sec across $count stocks',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                color: colors.subtle,
                fontFeatures: AppTheme.tabular,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One live cell. Everything outside [LiveQuote] — the frame, the symbol, the
/// company name — is built once and never rebuilt by a tick.
class _MarketTile extends StatelessWidget {
  const _MarketTile({required this.stock});

  final Stock stock;

  @override
  Widget build(BuildContext context) {
    return LiveQuote(
      symbol: stock.symbol,
      builder: (context, quote) => PriceFlash(
        quote: quote,
        borderRadius: BorderRadius.circular(12),
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: AppColors.of(context).border),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () =>
                Navigator.of(context).push(OrderTicketScreen.route(symbol: stock.symbol)),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: _TileContent(stock: stock, quote: quote),
            ),
          ),
        ),
      ),
    );
  }
}

class _TileContent extends StatelessWidget {
  const _TileContent({required this.stock, required this.quote});

  final Stock stock;
  final Quote quote;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final color = colors.forSign(quote.change.sign);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                stock.symbol,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
            Icon(
              quote.change.isNegative ? Icons.trending_down : Icons.trending_up,
              size: 14,
              color: color,
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          stock.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: colors.subtle),
        ),
        const Spacer(),
        TickerText(formatInr(quote.ltp), fontSize: 20, fontWeight: FontWeight.w600),
        const SizedBox(height: 2),
        TickerText(
          '${formatAmount(quote.change, showSign: true)} (${formatPercent(quote.changePercent)})',
          color: color,
          fontSize: 13,
        ),
      ],
    );
  }
}
