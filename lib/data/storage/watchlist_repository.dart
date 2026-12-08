import '../models/stock.dart';
import '../models/watchlist.dart';
import 'key_value_store.dart';

/// Reads and writes the user's watchlists.
class WatchlistRepository {
  WatchlistRepository(this._store);

  static const String _key = 'watchlists.v1';

  final KeyValueStore _store;

  /// Returns the saved watchlists, or a sensible starter set on first run.
  ///
  /// Unknown symbols are dropped on load so that a build which changes the
  /// universe cannot leave a watchlist pointing at an instrument the feed
  /// knows nothing about.
  List<Watchlist> load() {
    final raw = _store.read(_key);
    if (raw is! List) return defaultWatchlists();
    try {
      final lists = raw
          .cast<Map<String, dynamic>>()
          .map(Watchlist.fromJson)
          .map(
            (list) => list.copyWith(
              symbols: list.symbols.where(kStockBySymbol.containsKey).toList(),
            ),
          )
          .toList();
      return lists.isEmpty ? defaultWatchlists() : lists;
    } catch (_) {
      return defaultWatchlists();
    }
  }

  Future<void> save(List<Watchlist> watchlists) =>
      _store.write(_key, watchlists.map((w) => w.toJson()).toList());

  static List<Watchlist> defaultWatchlists() => [
    const Watchlist(
      id: 'default',
      name: 'My Watchlist',
      symbols: ['RELIANCE', 'TCS', 'INFY', 'HDFCBANK', 'SBIN'],
    ),
    const Watchlist(
      id: 'banking',
      name: 'Banking',
      symbols: ['HDFCBANK', 'ICICIBANK', 'SBIN', 'AXISBANK'],
    ),
  ];
}
