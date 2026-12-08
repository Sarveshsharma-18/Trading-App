import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/money.dart';
import '../../data/models/holding.dart';
import '../../data/models/stock.dart';
import '../../domain/portfolio_controller.dart';
import '../../domain/portfolio_live_view.dart';
import '../../widgets/live_quote.dart';
import '../ticket/order_ticket_screen.dart';

/// Portfolio with live P&L.
///
/// Three independently updating pieces, deliberately kept apart:
/// the summary header (rebuilds only when an aggregate number changes), the
/// row order (rebuilds only when the sort actually changes), and each row's
/// numbers (rebuild only when that symbol ticks).
class HoldingsScreen extends StatelessWidget {
  const HoldingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final liveView = context.read<PortfolioLiveView>();
    final portfolio = context.watch<PortfolioController>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Holdings'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Text(
                'Wallet ${formatInr(portfolio.walletBalance)}',
                style: TextStyle(
                  fontSize: 14,
                  color: colors.muted,
                  fontFeatures: AppTheme.tabular,
                ),
              ),
            ),
          ),
        ],
      ),
      body: !portfolio.hasHoldings
          ? const _EmptyHoldings()
          : Column(
              children: [
                _SummaryHeader(summary: liveView.summary),
                // The sort bar sits on the page tint, which separates the
                // totals above from the positions below without a rule.
                _SortBar(liveView: liveView),
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      border: Border(top: BorderSide(color: colors.border)),
                    ),
                    child: _HoldingsList(liveView: liveView, portfolio: portfolio),
                  ),
                ),
              ],
            ),
    );
  }
}

/// Aggregate totals. Bound to the summary notifier only, so a tick that does
/// not change any total does not touch this widget.
class _SummaryHeader extends StatelessWidget {
  const _SummaryHeader({required this.summary});

  final ValueListenable<PortfolioSummary> summary;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return ValueListenableBuilder<PortfolioSummary>(
      valueListenable: summary,
      builder: (context, value, _) {
        final color = colors.forSign(value.pnl.sign);
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(bottom: BorderSide(color: colors.border)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Total P&L',
                style: TextStyle(color: colors.subtle, fontSize: 14),
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  TickerText(
                    formatInr(value.pnl, showSign: true),
                    color: color,
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                  ),
                  const SizedBox(width: 8),
                  TickerText(formatPercent(value.pnlPercent), color: color, fontSize: 16),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _Metric(label: 'Invested', value: formatInr(value.invested)),
                  _Metric(label: 'Current value', value: formatInr(value.currentValue)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: colors.subtle, fontSize: 13)),
        const SizedBox(height: 2),
        TickerText(value, fontSize: 16),
      ],
    ),
  );
  }
}

class _SortBar extends StatefulWidget {
  const _SortBar({required this.liveView});

  final PortfolioLiveView liveView;

  @override
  State<_SortBar> createState() => _SortBarState();
}

class _SortBarState extends State<_SortBar> {
  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      // Horizontal scroll rather than a fixed row: the chip labels grow with
      // the user's text-size setting, and a sort control that clips is worse
      // than one that scrolls.
      child: Row(
        children: [
          Text('Sort', style: TextStyle(color: colors.subtle, fontSize: 14)),
          const SizedBox(width: 8),
          for (final option in HoldingSort.values)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: _SortChip(
                label: option.label,
                selected: widget.liveView.sort == option,
                descending: widget.liveView.descending,
                onTap: () => setState(() => widget.liveView.applySort(option)),
              ),
            ),
        ],
      ),
    );
  }
}

class _SortChip extends StatelessWidget {
  const _SortChip({
    required this.label,
    required this.selected,
    required this.descending,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool descending;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ChoiceChip(
    label: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: const TextStyle(fontSize: 14)),
        if (selected)
          Icon(descending ? Icons.arrow_downward : Icons.arrow_upward, size: 12),
      ],
    ),
    selected: selected,
    showCheckmark: false,
    visualDensity: VisualDensity.compact,
    onSelected: (_) => onTap(),
  );
}

/// The list rebuilds only when the *order* changes; the rows inside it hold
/// their own live subscriptions.
class _HoldingsList extends StatelessWidget {
  const _HoldingsList({required this.liveView, required this.portfolio});

  final PortfolioLiveView liveView;
  final PortfolioController portfolio;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<String>>(
      valueListenable: liveView.sortedSymbols,
      builder: (context, symbols, _) => ListView.separated(
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: symbols.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final holding = portfolio.holdingOf(symbols[index]);
          if (holding == null) return const SizedBox.shrink();
          return _HoldingRow(key: ValueKey(holding.symbol), holding: holding);
        },
      ),
    );
  }
}

class _HoldingRow extends StatelessWidget {
  const _HoldingRow({super.key, required this.holding});

  final Holding holding;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return InkWell(
      onTap: () =>
          Navigator.of(context).push(OrderTicketScreen.route(symbol: holding.symbol)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: LiveQuote(
          symbol: holding.symbol,
          builder: (context, quote) {
            final pnl = holding.unrealisedPnl(quote.ltp);
            final color = colors.forSign(pnl.sign);
            return Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            holding.symbol,
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${holding.quantity} qty · avg ${formatAmount(holding.avgCost)}',
                            style: TextStyle(
                              fontSize: 13,
                              color: colors.subtle,
                              fontFeatures: AppTheme.tabular,
                            ),
                          ),
                        ],
                      ),
                    ),
                    PriceFlash(
                      quote: quote,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            TickerText(
                              formatInr(pnl, showSign: true),
                              color: color,
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                            const SizedBox(height: 2),
                            TickerText(
                              formatPercent(holding.unrealisedPnlPercent(quote.ltp)),
                              color: color,
                              fontSize: 13,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _Cell(label: 'LTP', value: formatAmount(quote.ltp)),
                    _Cell(label: 'Invested', value: formatAmount(holding.invested)),
                    _Cell(
                      label: 'Current',
                      value: formatAmount(holding.currentValue(quote.ltp)),
                      align: CrossAxisAlignment.end,
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.label,
    required this.value,
    this.align = CrossAxisAlignment.start,
  });

  final String label;
  final String value;
  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Expanded(
    child: Column(
      crossAxisAlignment: align,
      children: [
        Text(label, style: TextStyle(fontSize: 12, color: colors.subtle)),
        const SizedBox(height: 1),
        TickerText(value, fontSize: 14, fontWeight: FontWeight.w400),
      ],
    ),
  );
  }
}

class _EmptyHoldings extends StatelessWidget {
  const _EmptyHoldings();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.pie_chart_outline, size: 48, color: colors.faint),
        const SizedBox(height: 12),
        Text('No holdings yet', style: TextStyle(color: colors.muted)),
        const SizedBox(height: 4),
        Text(
          'Buy a stock from the Market or a watchlist to start a position.',
          textAlign: TextAlign.center,
          style: TextStyle(color: colors.faint, fontSize: 14),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).push(
            OrderTicketScreen.route(symbol: kStockUniverse.first.symbol),
          ),
          icon: const Icon(Icons.add),
          label: const Text('Place an order'),
        ),
      ],
    ),
  );
  }
}
