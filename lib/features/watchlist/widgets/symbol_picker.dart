import 'package:flutter/material.dart';

import '../../../core/app_theme.dart';
import '../../../core/money.dart';
import '../../../data/models/stock.dart';
import '../../../widgets/live_quote.dart';

/// Sheet listing the 10 available stocks, with the ones already in the
/// watchlist marked and disabled so a symbol cannot be added twice.
class SymbolPicker extends StatelessWidget {
  const SymbolPicker({super.key, required this.existing});

  final Set<String> existing;

  static Future<String?> show(BuildContext context, {required Set<String> existing}) =>
      showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (_) => SymbolPicker(existing: existing),
      );

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text('Add stock', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: kStockUniverse.length,
              itemBuilder: (context, index) {
                final stock = kStockUniverse[index];
                final added = existing.contains(stock.symbol);
                return ListTile(
                  dense: true,
                  // Not `enabled: false` for the already-added rows: Material
                  // greys a disabled tile so far down that the symbol becomes
                  // unreadable in light mode. The tile is made inert with a
                  // null onTap instead, and the check mark carries the state.
                  title: Text(
                    stock.symbol,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: added ? colors.subtle : colors.strong,
                    ),
                  ),
                  subtitle: Text(
                    stock.name,
                    style: TextStyle(fontSize: 13, color: colors.subtle),
                  ),
                  trailing: added
                      ? Icon(Icons.check, size: 18, color: colors.faint)
                      : LiveQuote(
                          symbol: stock.symbol,
                          builder: (context, quote) => TickerText(
                            formatInr(quote.ltp),
                            color: colors.forSign(quote.change.sign),
                            fontSize: 15,
                          ),
                        ),
                  onTap: added ? null : () => Navigator.pop(context, stock.symbol),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
