import 'package:flutter/material.dart';

import '../data/storage/key_value_store.dart';

/// Holds the user's appearance choice and writes it through on every change.
///
/// The default is [ThemeMode.system]: on a phone the OS already knows whether
/// the user wants a light or dark interface, and a trading app that ignores
/// that is the one app on the device that glares at 11pm.
class ThemeController extends ChangeNotifier {
  ThemeController(this._store) : _mode = _read(_store);

  static const String storageKey = 'appearance.themeMode.v1';

  final KeyValueStore _store;
  ThemeMode _mode;

  ThemeMode get mode => _mode;

  set mode(ThemeMode value) {
    if (value == _mode) return;
    _mode = value;
    _store.write(storageKey, value.name);
    notifyListeners();
  }

  static ThemeMode _read(KeyValueStore store) {
    final raw = store.read(storageKey);
    if (raw is! String) return ThemeMode.system;
    // An unrecognised value (an older build, a hand-edited preference) falls
    // back rather than throwing on startup.
    return ThemeMode.values.asNameMap()[raw] ?? ThemeMode.system;
  }

  /// Label for the appearance picker.
  static String labelOf(ThemeMode mode) => switch (mode) {
    ThemeMode.system => 'System',
    ThemeMode.light => 'Light',
    ThemeMode.dark => 'Dark',
  };

  static IconData iconOf(ThemeMode mode) => switch (mode) {
    ThemeMode.system => Icons.brightness_auto_outlined,
    ThemeMode.light => Icons.light_mode_outlined,
    ThemeMode.dark => Icons.dark_mode_outlined,
  };
}
