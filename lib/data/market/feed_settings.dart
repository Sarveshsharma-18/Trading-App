import 'package:flutter/foundation.dart';

/// Tuning knobs for the mock feed, surfaced in the in-app debug screen.
class FeedSettings extends ChangeNotifier {
  FeedSettings({double ticksPerSecondPerSymbol = kDefaultTickRate})
    : _ticksPerSecondPerSymbol = ticksPerSecondPerSymbol;

  /// A realistic resting rate: each symbol prints a couple of times a second.
  static const double kDefaultTickRate = 2;

  /// Selectable rates. The top of the range is the stress setting: 20 ticks a
  /// second across 10 symbols is 200 ticks/sec, well past the 50/sec the
  /// brief asks the UI to survive.
  static const List<double> kRatePresets = [0.5, 1, 2, 5, 10, 20];

  double _ticksPerSecondPerSymbol;
  double get ticksPerSecondPerSymbol => _ticksPerSecondPerSymbol;
  set ticksPerSecondPerSymbol(double value) {
    if (value == _ticksPerSecondPerSymbol) return;
    _ticksPerSecondPerSymbol = value;
    notifyListeners();
  }

  /// Total ticks per second the feed is currently generating.
  double totalTicksPerSecond(int symbolCount) => _ticksPerSecondPerSymbol * symbolCount;

  bool _paused = false;
  bool get paused => _paused;
  set paused(bool value) {
    if (value == _paused) return;
    _paused = value;
    notifyListeners();
  }
}
