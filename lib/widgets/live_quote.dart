import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../data/market/market_feed.dart';
import '../data/models/quote.dart';

/// Rebuilds [builder] whenever [symbol] ticks — and never for any other reason.
///
/// This is the mechanism behind "only the affected cells visibly change". The
/// widget above it (the row, the list, the screen) is built once; only the
/// subtree inside this builder is rebuilt on a tick, and only for the one
/// symbol it is bound to. Binding is by symbol rather than by list position,
/// so reordering or removing rows cannot leave a row showing another symbol's
/// price.
class LiveQuote extends StatelessWidget {
  const LiveQuote({super.key, required this.symbol, required this.builder});

  final String symbol;
  final Widget Function(BuildContext context, Quote quote) builder;

  @override
  Widget build(BuildContext context) {
    final feed = context.read<MarketFeed>();
    return ValueListenableBuilder<Quote>(
      valueListenable: feed.listenableOf(symbol),
      builder: (context, quote, _) => builder(context, quote),
    );
  }
}

/// Briefly tints its background green or red when the price moves.
///
/// The flash is driven by an [AnimationController] rather than by rebuilding
/// on every animation frame: only the [DecoratedBox] repaints as the tint
/// fades, so a flashing row costs a repaint, not a rebuild.
class PriceFlash extends StatefulWidget {
  const PriceFlash({super.key, required this.quote, required this.child, this.borderRadius});

  final Quote quote;
  final Widget child;
  final BorderRadius? borderRadius;

  static const Duration duration = Duration(milliseconds: 420);

  @override
  State<PriceFlash> createState() => _PriceFlashState();
}

class _PriceFlashState extends State<PriceFlash> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: PriceFlash.duration,
  );
  Color _flashColor = Colors.transparent;

  /// Set eagerly in [initState]: a `late` initializer would not run until the
  /// first read, which happens inside [didUpdateWidget] — by which point
  /// `widget` is already the new quote, and the very first tick would compare
  /// equal to itself and never flash.
  late int _lastSequence;

  @override
  void initState() {
    super.initState();
    _lastSequence = widget.quote.sequence;
  }

  @override
  void didUpdateWidget(PriceFlash oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Compare sequence, not price: a price that ticks back to a value it
    // already had is still a tick and should still flash.
    if (widget.quote.sequence == _lastSequence) return;
    _lastSequence = widget.quote.sequence;
    final colors = AppColors.of(context);
    switch (widget.quote.direction) {
      case TickDirection.up:
        _flashColor = colors.up;
      case TickDirection.down:
        _flashColor = colors.down;
      case TickDirection.flat:
        return;
    }
    // Snap to full tint, then fade it out.
    _controller.reverse(from: 1);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, child) => DecoratedBox(
      decoration: BoxDecoration(
        color: _flashColor.withValues(
          alpha: AppColors.of(context).flashAlpha * _controller.value,
        ),
        borderRadius: widget.borderRadius ?? BorderRadius.circular(6),
      ),
      child: child,
    ),
    child: widget.child,
  );
}
