import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';

import '../core/money.dart';
import '../data/market/market_feed.dart';
import 'portfolio_controller.dart';

enum HoldingSort {
  pnl('P&L'),
  symbol('Symbol'),
  currentValue('Value');

  const HoldingSort(this.label);
  final String label;
}

/// Aggregate portfolio numbers at one instant.
@immutable
class PortfolioSummary {
  const PortfolioSummary({
    required this.invested,
    required this.currentValue,
    required this.pnl,
    required this.pnlPercent,
  });

  static final PortfolioSummary empty = PortfolioSummary(
    invested: zero,
    currentValue: zero,
    pnl: zero,
    pnlPercent: zero,
  );

  final Decimal invested;
  final Decimal currentValue;
  final Decimal pnl;
  final Decimal pnlPercent;

  @override
  bool operator ==(Object other) =>
      other is PortfolioSummary &&
      other.invested == invested &&
      other.currentValue == currentValue &&
      other.pnl == pnl &&
      other.pnlPercent == pnlPercent;

  @override
  int get hashCode => Object.hash(invested, currentValue, pnl, pnlPercent);
}

/// Derives the live portfolio numbers that depend on *every* price at once:
/// the summary row and the P&L sort order.
///
/// Individual holding rows do not go through here — each row binds to its own
/// symbol and repaints itself. This class exists for the two things a single
/// row cannot compute on its own, and it recomputes them at most once per
/// flushed batch, publishing only when the result actually changed. That is
/// what keeps a resort from running 200 times a second at the stress rate,
/// and what stops an unchanged summary from rebuilding the header.
class PortfolioLiveView {
  PortfolioLiveView({required this.feed, required this.portfolio}) {
    feed.batches.addListener(_recompute);
    portfolio.addListener(_recompute);
    _recompute();
  }

  final MarketFeed feed;
  final PortfolioController portfolio;

  final ValueNotifier<PortfolioSummary> summary = ValueNotifier(PortfolioSummary.empty);

  /// Held symbols in display order.
  final ValueNotifier<List<String>> sortedSymbols = ValueNotifier(const []);

  HoldingSort _sort = HoldingSort.pnl;
  HoldingSort get sort => _sort;

  bool _descending = true;
  bool get descending => _descending;

  /// Selecting a new field applies its natural direction (largest P&L and
  /// largest value first; symbols A–Z). Selecting the current field again
  /// flips it.
  void applySort(HoldingSort sort) {
    if (_sort == sort) {
      _descending = !_descending;
    } else {
      _sort = sort;
      _descending = sort != HoldingSort.symbol;
    }
    _recompute();
  }

  void _recompute() {
    final holdings = portfolio.holdings;
    if (holdings.isEmpty) {
      summary.value = PortfolioSummary.empty;
      if (sortedSymbols.value.isNotEmpty) sortedSymbols.value = const [];
      return;
    }

    var invested = zero;
    var currentValue = zero;
    final pnlBySymbol = <String, Decimal>{};
    final valueBySymbol = <String, Decimal>{};

    for (final holding in holdings.values) {
      final ltp = feed.quoteOf(holding.symbol).ltp;
      final value = holding.currentValue(ltp);
      invested += holding.invested;
      currentValue += value;
      valueBySymbol[holding.symbol] = value;
      pnlBySymbol[holding.symbol] = value - holding.invested;
    }

    final pnl = currentValue - invested;
    // The summary is the exact sum of the rows because every term above is a
    // Decimal; it can never drift away from what the rows display.
    final next = PortfolioSummary(
      invested: invested,
      currentValue: currentValue,
      pnl: pnl,
      pnlPercent: percentOf(pnl, invested),
    );
    if (next != summary.value) summary.value = next;

    final symbols = holdings.keys.toList()
      ..sort((a, b) {
        final comparison = switch (_sort) {
          HoldingSort.pnl => pnlBySymbol[a]!.compareTo(pnlBySymbol[b]!),
          HoldingSort.currentValue => valueBySymbol[a]!.compareTo(valueBySymbol[b]!),
          HoldingSort.symbol => a.compareTo(b),
        };
        final directed = _descending ? -comparison : comparison;
        // Ties resolve by symbol so the order never flickers between two rows
        // that momentarily share a P&L.
        return directed != 0 ? directed : a.compareTo(b);
      });
    if (!listEquals(symbols, sortedSymbols.value)) sortedSymbols.value = symbols;
  }

  void dispose() {
    feed.batches.removeListener(_recompute);
    portfolio.removeListener(_recompute);
    summary.dispose();
    sortedSymbols.dispose();
  }
}
