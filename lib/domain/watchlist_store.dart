import 'package:flutter/foundation.dart';

import '../data/models/watchlist.dart';
import '../data/storage/watchlist_repository.dart';

/// Owns the user's watchlists and keeps them persisted.
///
/// Every mutation writes through to storage immediately, so there is no
/// "unsaved" window: whatever the user last saw is what comes back after a
/// restart, even if the app is killed rather than closed.
class WatchlistStore extends ChangeNotifier {
  WatchlistStore(this._repository) : _watchlists = _repository.load() {
    _selectedId = _watchlists.first.id;
  }

  final WatchlistRepository _repository;

  List<Watchlist> _watchlists;
  List<Watchlist> get watchlists => List.unmodifiable(_watchlists);

  late String _selectedId;
  String get selectedId => _selectedId;

  Watchlist get selected =>
      _watchlists.firstWhere((w) => w.id == _selectedId, orElse: () => _watchlists.first);

  void select(String id) {
    if (_selectedId == id || !_watchlists.any((w) => w.id == id)) return;
    _selectedId = id;
    notifyListeners();
  }

  Watchlist create(String name) {
    final watchlist = Watchlist(id: _newId(), name: name.trim(), symbols: const []);
    _watchlists = [..._watchlists, watchlist];
    _selectedId = watchlist.id;
    _commit();
    return watchlist;
  }

  void rename(String id, String name) {
    _replace(id, (w) => w.copyWith(name: name.trim()));
  }

  /// Deletes a watchlist. The last one is never deleted — an app with no
  /// watchlist at all has no coherent state to show — so deleting it clears
  /// it instead.
  void delete(String id) {
    if (_watchlists.length == 1) {
      _replace(id, (w) => w.copyWith(symbols: const []));
      return;
    }
    _watchlists = _watchlists.where((w) => w.id != id).toList();
    if (_selectedId == id) _selectedId = _watchlists.first.id;
    _commit();
  }

  /// Adds [symbol] unless the list already holds it. Watchlists are sets: the
  /// same symbol twice in one list would give the user two rows that always
  /// move together, which is never what they meant.
  void addSymbol(String listId, String symbol) {
    _replace(listId, (w) {
      if (w.symbols.contains(symbol)) return w;
      return w.copyWith(symbols: [...w.symbols, symbol]);
    });
  }

  void removeSymbol(String listId, String symbol) {
    _replace(listId, (w) => w.copyWith(symbols: w.symbols.where((s) => s != symbol).toList()));
  }

  /// Moves the symbol at [oldIndex] to [newIndex], using the index convention
  /// of [ReorderableListView] (the item is conceptually removed first).
  void reorder(String listId, int oldIndex, int newIndex) {
    _replace(listId, (w) {
      final symbols = [...w.symbols];
      if (oldIndex < 0 || oldIndex >= symbols.length) return w;
      final target = newIndex > oldIndex ? newIndex - 1 : newIndex;
      final symbol = symbols.removeAt(oldIndex);
      symbols.insert(target.clamp(0, symbols.length), symbol);
      return w.copyWith(symbols: symbols);
    });
  }

  void _replace(String id, Watchlist Function(Watchlist) update) {
    final index = _watchlists.indexWhere((w) => w.id == id);
    if (index == -1) return;
    final current = _watchlists[index];
    final updated = update(current);
    if (identical(updated, current)) return;
    _watchlists = [..._watchlists]..[index] = updated;
    _commit();
  }

  void _commit() {
    notifyListeners();
    _repository.save(_watchlists);
  }

  String _newId() => 'wl_${DateTime.now().microsecondsSinceEpoch}';
}
