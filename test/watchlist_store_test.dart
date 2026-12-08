import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/data/storage/key_value_store.dart';
import 'package:trading_app/data/storage/watchlist_repository.dart';
import 'package:trading_app/domain/watchlist_store.dart';

void main() {
  late InMemoryStore store;
  late WatchlistStore watchlists;

  setUp(() {
    store = InMemoryStore();
    watchlists = WatchlistStore(WatchlistRepository(store));
  });

  /// A fresh store over the same storage is what a relaunch does.
  WatchlistStore relaunch() => WatchlistStore(WatchlistRepository(store));

  test('seeds a starter set on first run', () {
    expect(watchlists.watchlists, isNotEmpty);
    expect(watchlists.selected.symbols, contains('RELIANCE'));
  });

  test('creates, renames and deletes lists', () {
    final created = watchlists.create('Momentum');
    expect(watchlists.selectedId, created.id);
    expect(watchlists.selected.isEmpty, isTrue);

    watchlists.rename(created.id, 'Swing');
    expect(watchlists.selected.name, 'Swing');

    watchlists.delete(created.id);
    expect(watchlists.watchlists.any((w) => w.id == created.id), isFalse);
  });

  test('clears rather than deletes the last remaining list', () {
    for (final watchlist in watchlists.watchlists.skip(1).toList()) {
      watchlists.delete(watchlist.id);
    }
    final last = watchlists.watchlists.single;
    watchlists.delete(last.id);

    expect(watchlists.watchlists.length, 1, reason: 'the app always has a list to show');
    expect(watchlists.watchlists.single.isEmpty, isTrue);
  });

  test('adds a symbol once and removes it', () {
    final id = watchlists.create('Test').id;
    watchlists.addSymbol(id, 'ITC');
    watchlists.addSymbol(id, 'ITC');
    expect(watchlists.selected.symbols, ['ITC']);

    watchlists.removeSymbol(id, 'ITC');
    expect(watchlists.selected.symbols, isEmpty);
  });

  group('reorder', () {
    late String id;

    setUp(() {
      id = watchlists.create('Test').id;
      for (final symbol in ['ITC', 'LT', 'SBIN', 'INFY']) {
        watchlists.addSymbol(id, symbol);
      }
    });

    test('moves an item down using the ReorderableListView index convention', () {
      watchlists.reorder(id, 0, 3);
      expect(watchlists.selected.symbols, ['LT', 'SBIN', 'ITC', 'INFY']);
    });

    test('moves an item up', () {
      watchlists.reorder(id, 3, 0);
      expect(watchlists.selected.symbols, ['INFY', 'ITC', 'LT', 'SBIN']);
    });

    test('ignores an out-of-range index instead of throwing', () {
      watchlists.reorder(id, 9, 0);
      expect(watchlists.selected.symbols, ['ITC', 'LT', 'SBIN', 'INFY']);
    });
  });

  test('lists, order and membership survive a restart', () {
    final id = watchlists.create('Energy').id;
    watchlists.addSymbol(id, 'RELIANCE');
    watchlists.addSymbol(id, 'ITC');
    watchlists.addSymbol(id, 'LT');
    watchlists.reorder(id, 2, 0);
    watchlists.removeSymbol(id, 'ITC');

    final reloaded = relaunch();
    final energy = reloaded.watchlists.firstWhere((w) => w.name == 'Energy');
    expect(energy.symbols, ['LT', 'RELIANCE'], reason: 'order and removal both persisted');
  });

  test('drops symbols that are no longer in the universe', () {
    store.write('watchlists.v1', [
      {
        'id': 'x',
        'name': 'Legacy',
        'symbols': ['RELIANCE', 'DELISTED'],
      },
    ]);
    expect(relaunch().watchlists.single.symbols, ['RELIANCE']);
  });

  test('falls back to defaults if stored state is corrupt', () {
    store.write('watchlists.v1', {'unexpected': 'shape'});
    expect(relaunch().watchlists.length, WatchlistRepository.defaultWatchlists().length);
  });
}
