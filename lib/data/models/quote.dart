import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';

import '../../core/money.dart';

/// Direction of the most recent tick, used to pick the flash colour.
enum TickDirection { up, down, flat }

/// An immutable price snapshot for one symbol.
///
/// Quotes are replaced wholesale on every tick rather than mutated, so a
/// widget that captured a quote can never observe it changing underneath it.
@immutable
class Quote {
  const Quote({
    required this.symbol,
    required this.ltp,
    required this.previousClose,
    required this.previousLtp,
    required this.direction,
    required this.sequence,
  });

  /// The opening quote for a symbol, before any tick has been generated.
  const Quote.initial({
    required this.symbol,
    required Decimal price,
    required this.previousClose,
  }) : ltp = price,
       previousLtp = price,
       direction = TickDirection.flat,
       sequence = 0;

  final String symbol;

  /// Last traded price.
  final Decimal ltp;

  /// Yesterday's close, the baseline for [change].
  final Decimal previousClose;

  /// The price before this tick, the baseline for [direction].
  final Decimal previousLtp;

  final TickDirection direction;

  /// Monotonically increasing per symbol. Lets a widget tell "same price
  /// again" apart from "no tick received", and makes the flash retrigger even
  /// when a price ticks back to a value it already had.
  final int sequence;

  Decimal get change => ltp - previousClose;

  Decimal get changePercent => percentOf(change, previousClose);

  /// Applies a new last-traded price, carrying the baselines forward.
  Quote tick(Decimal price) => Quote(
    symbol: symbol,
    ltp: price,
    previousClose: previousClose,
    previousLtp: ltp,
    direction: price > ltp
        ? TickDirection.up
        : price < ltp
        ? TickDirection.down
        : TickDirection.flat,
    sequence: sequence + 1,
  );
}
