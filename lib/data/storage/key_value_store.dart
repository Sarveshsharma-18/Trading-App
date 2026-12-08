import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Thin JSON-over-SharedPreferences store.
///
/// Repositories depend on this interface rather than on SharedPreferences
/// directly, which keeps them testable with an in-memory map and leaves room
/// to swap in a real database later without touching feature code.
abstract class KeyValueStore {
  Object? read(String key);
  Future<void> write(String key, Object value);
  Future<void> remove(String key);
}

class PreferencesStore implements KeyValueStore {
  PreferencesStore(this._prefs);

  final SharedPreferences _prefs;

  static Future<PreferencesStore> open() async =>
      PreferencesStore(await SharedPreferences.getInstance());

  @override
  Object? read(String key) {
    final raw = _prefs.getString(key);
    if (raw == null) return null;
    try {
      return jsonDecode(raw);
    } on FormatException {
      // Corrupt or half-written state must never brick the app: drop it and
      // fall back to defaults.
      _prefs.remove(key);
      return null;
    }
  }

  @override
  Future<void> write(String key, Object value) => _prefs.setString(key, jsonEncode(value));

  @override
  Future<void> remove(String key) => _prefs.remove(key);
}

/// In-memory implementation for tests.
class InMemoryStore implements KeyValueStore {
  final Map<String, Object> _values = {};

  @override
  Object? read(String key) => _values[key];

  @override
  Future<void> write(String key, Object value) async =>
      _values[key] = jsonDecode(jsonEncode(value)) as Object;

  @override
  Future<void> remove(String key) async => _values.remove(key);
}
