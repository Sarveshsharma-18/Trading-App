import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/money.dart';
import 'live_quote.dart';

/// One symbol row: symbol, name, LTP, change and change %.
///
/// The row itself is built once. Only the price block inside [LiveQuote] is
/// rebuilt on a tick, and it is bound to [symbol] rather than to the row's
/// position, so dragging rows around cannot make a row show another symbol's
/// price.
class QuoteRow extends StatelessWidget {
  const QuoteRow({
    super.key,
    required this.symbol,
    required this.name,
    this.onTap,
    this.trailing,
    this.leading,
  });

  final String symbol;
  final String name;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 8)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(symbol, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: colors.subtle),
                  ),
                ],
              ),
            ),
            LiveQuote(
              symbol: symbol,
              builder: (context, quote) => PriceFlash(
                quote: quote,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      TickerText(formatInr(quote.ltp), fontSize: 17, fontWeight: FontWeight.w600),
                      const SizedBox(height: 2),
                      TickerText(
                        '${formatAmount(quote.change, showSign: true)} '
                        '(${formatPercent(quote.changePercent)})',
                        color: colors.forSign(quote.change.sign),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 4), trailing!],
          ],
        ),
      ),
    );
  }
}
