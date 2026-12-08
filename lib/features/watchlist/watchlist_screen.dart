import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';

import '../../data/models/stock.dart';
import '../../data/models/watchlist.dart';
import '../../domain/watchlist_store.dart';
import '../../widgets/quote_row.dart';
import '../settings/feed_settings_screen.dart';
import '../ticket/order_ticket_screen.dart';
import 'widgets/symbol_picker.dart';

/// Multiple watchlists, each an ordered set of symbols.
///
/// Lists are switched with a tab bar; every mutation (add, remove, reorder,
/// rename, delete) writes straight through to storage.
class WatchlistScreen extends StatelessWidget {
  const WatchlistScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<WatchlistStore>();
    final watchlists = store.watchlists;
    final selected = store.selected;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Watchlists'),
        actions: [
          IconButton(
            tooltip: 'Add stock',
            icon: const Icon(Icons.add),
            onPressed: () => _addSymbol(context, store, selected),
          ),
          IconButton(
            tooltip: 'Feed settings',
            icon: const Icon(Icons.tune),
            onPressed: () =>
                Navigator.of(context).push(FeedSettingsScreen.route()),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: _WatchlistTabs(
            watchlists: watchlists,
            selectedId: store.selectedId,
            onSelect: store.select,
            onCreate: () => _createWatchlist(context, store),
            onManage: (watchlist) =>
                _manageWatchlist(context, store, watchlist),
          ),
        ),
      ),
      body: selected.isEmpty
          ? _EmptyWatchlist(onAdd: () => _addSymbol(context, store, selected))
          : _SymbolList(watchlist: selected, store: store),
    );
  }

  Future<void> _addSymbol(
    BuildContext context,
    WatchlistStore store,
    Watchlist list,
  ) async {
    final symbol = await SymbolPicker.show(
      context,
      existing: list.symbols.toSet(),
    );
    if (symbol != null) store.addSymbol(list.id, symbol);
  }

  Future<void> _createWatchlist(
    BuildContext context,
    WatchlistStore store,
  ) async {
    final name = await _promptForName(context, title: 'New watchlist');
    if (name != null && name.isNotEmpty) store.create(name);
  }

  Future<void> _manageWatchlist(
    BuildContext context,
    WatchlistStore store,
    Watchlist watchlist,
  ) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Rename'),
              onTap: () => Navigator.pop(context, 'rename'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: Text(
                store.watchlists.length == 1
                    ? 'Clear all stocks'
                    : 'Delete watchlist',
              ),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted || action == null) return;

    if (action == 'rename') {
      final name = await _promptForName(
        context,
        title: 'Rename',
        initial: watchlist.name,
      );
      if (name != null && name.isNotEmpty) store.rename(watchlist.id, name);
    } else {
      store.delete(watchlist.id);
    }
  }

  Future<String?> _promptForName(
    BuildContext context, {
    required String title,
    String initial = '',
  }) {
    final controller = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'Watchlist name'),
          onSubmitted: (value) => Navigator.pop(context, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    ).whenComplete(controller.dispose);
  }
}

class _WatchlistTabs extends StatelessWidget {
  const _WatchlistTabs({
    required this.watchlists,
    required this.selectedId,
    required this.onSelect,
    required this.onCreate,
    required this.onManage,
  });

  final List<Watchlist> watchlists;
  final String selectedId;
  final ValueChanged<String> onSelect;
  final VoidCallback onCreate;
  final ValueChanged<Watchlist> onManage;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          for (final watchlist in watchlists)
            Padding(
              padding: const EdgeInsets.only(right: 8, top: 6, bottom: 6),
              child: InputChip(
                label: Text('${watchlist.name}  ${watchlist.symbols.length}'),
                selected: watchlist.id == selectedId,
                showCheckmark: false,
                onSelected: (_) => onSelect(watchlist.id),
                // The overflow menu acts on the chip's own list, so renaming
                // or deleting never needs it to be selected first.
                onDeleted: () => onManage(watchlist),
                deleteIcon: const Icon(Icons.more_vert, size: 16),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: ActionChip(
              avatar: const Icon(Icons.add, size: 16),
              label: const Text('New'),
              onPressed: onCreate,
            ),
          ),
        ],
      ),
    );
  }
}

class _SymbolList extends StatelessWidget {
  const _SymbolList({required this.watchlist, required this.store});

  final Watchlist watchlist;
  final WatchlistStore store;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface),
      child: ReorderableListView.builder(
        padding: const EdgeInsets.only(bottom: 24),
        // The row supplies its own drag handle, so the platform default one is
        // turned off to avoid two drag targets on the same row.
        buildDefaultDragHandles: false,
        itemCount: watchlist.symbols.length,
        onReorder: (oldIndex, newIndex) =>
            store.reorder(watchlist.id, oldIndex, newIndex),
        itemBuilder: (context, index) {
          final symbol = watchlist.symbols[index];
          return Dismissible(
            // Keyed by symbol, not index: the key has to follow the row through
            // a reorder, otherwise the list would animate the wrong item.
            key: ValueKey('${watchlist.id}:$symbol'),
            direction: DismissDirection.endToStart,
            // The swipe track is derived from the loss colour rather than
            // hardcoded, so it is a tint of the palette in either theme.
            background: ColoredBox(
              color: colors.down.withValues(alpha: 0.16),
              child: Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 20),
                  child: Icon(Icons.delete_outline, color: colors.down),
                ),
              ),
            ),
            onDismissed: (_) => store.removeSymbol(watchlist.id, symbol),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                QuoteRow(
                  symbol: symbol,
                  name: kStockBySymbol[symbol]!.name,
                  onTap: () => Navigator.of(
                    context,
                  ).push(OrderTicketScreen.route(symbol: symbol)),
                  trailing: ReorderableDragStartListener(
                    index: index,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                      child: Icon(
                        Icons.drag_handle,
                        size: 20,
                        color: colors.faint,
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _EmptyWatchlist extends StatelessWidget {
  const _EmptyWatchlist({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.playlist_add, size: 48, color: colors.faint),
          const SizedBox(height: 12),
          Text(
            'No stocks in this watchlist',
            style: TextStyle(color: colors.muted),
          ),
          const SizedBox(height: 4),
          Text(
            'Add from the 10 available stocks to track live prices.',
            style: TextStyle(color: colors.faint, fontSize: 14),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add),
            label: const Text('Add stock'),
          ),
        ],
      ),
    );
  }
}
