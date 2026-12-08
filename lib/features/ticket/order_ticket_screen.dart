import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/money.dart';
import '../../data/market/market_feed.dart';
import '../../data/models/order.dart';
import '../../data/models/quote.dart';
import '../../data/models/stock.dart';
import '../../domain/order_ticket.dart';
import '../../domain/portfolio_controller.dart';
import '../../widgets/live_quote.dart';
import 'order_confirmation_screen.dart';

/// Buy/sell ticket for a single stock.
///
/// Opened pre-filled from any row in the app. The LTP shown here is the same
/// live quote the watchlist shows, and the order fills at whatever that quote
/// says at the instant Submit is tapped — not at the price captured when the
/// screen opened.
class OrderTicketScreen extends StatefulWidget {
  const OrderTicketScreen({super.key, required this.symbol, this.side = OrderSide.buy});

  final String symbol;
  final OrderSide side;

  static Route<void> route({required String symbol, OrderSide side = OrderSide.buy}) =>
      MaterialPageRoute(builder: (_) => OrderTicketScreen(symbol: symbol, side: side));

  @override
  State<OrderTicketScreen> createState() => _OrderTicketScreenState();
}

class _OrderTicketScreenState extends State<OrderTicketScreen> {
  final TextEditingController _quantity = TextEditingController(text: '1');
  late OrderSide _side = widget.side;

  /// Set only when the account rejects an order at submission time, which can
  /// happen even with a clean form if the price moved between the last
  /// keystroke and the tap.
  String? _submissionError;

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  void _setSide(OrderSide side) {
    if (_side == side) return;
    setState(() {
      _side = side;
      _submissionError = null;
    });
  }

  void _submit(BuildContext context) {
    final feed = context.read<MarketFeed>();
    final portfolio = context.read<PortfolioController>();

    // Read the price at this exact moment: this is the fill price, and it is
    // also what the order is re-validated against.
    final fillPrice = feed.quoteOf(widget.symbol).ltp;
    final outcome = portfolio.submit(
      symbol: widget.symbol,
      side: _side,
      quantityText: _quantity.text,
      fillPrice: fillPrice,
    );

    if (!outcome.isFilled) {
      setState(() => _submissionError = outcome.rejectionReason);
      return;
    }
    Navigator.of(context).pushReplacement(
      OrderConfirmationScreen.route(
        order: outcome.order!,
        balanceAfter: portfolio.walletBalance,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final stock = kStockBySymbol[widget.symbol]!;
    final portfolio = context.watch<PortfolioController>();
    final quantityHeld = portfolio.quantityHeld(widget.symbol);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(stock.symbol, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            Text(stock.name, style: TextStyle(fontSize: 14, color: colors.subtle)),
          ],
        ),
      ),
      // Rebuilding on every tick is scoped to this builder, so typing in the
      // quantity field is never interrupted by a price update.
      body: LiveQuote(
        symbol: widget.symbol,
        builder: (context, quote) => _TicketBody(
          quote: quote,
          side: _side,
          quantityController: _quantity,
          quantityHeld: quantityHeld,
          walletBalance: portfolio.walletBalance,
          submissionError: _submissionError,
          onSideChanged: _setSide,
          onQuantityChanged: () => setState(() => _submissionError = null),
          onSubmit: () => _submit(context),
        ),
      ),
    );
  }
}

class _TicketBody extends StatelessWidget {
  const _TicketBody({
    required this.quote,
    required this.side,
    required this.quantityController,
    required this.quantityHeld,
    required this.walletBalance,
    required this.submissionError,
    required this.onSideChanged,
    required this.onQuantityChanged,
    required this.onSubmit,
  });

  final Quote quote;
  final OrderSide side;
  final TextEditingController quantityController;
  final int quantityHeld;
  final Decimal walletBalance;
  final String? submissionError;
  final ValueChanged<OrderSide> onSideChanged;
  final VoidCallback onQuantityChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final validation = OrderTicket.validate(
      symbol: quote.symbol,
      side: side,
      quantityText: quantityController.text,
      ltp: quote.ltp,
      walletBalance: walletBalance,
      quantityHeld: quantityHeld,
    );
    // Show a projected value for any parseable quantity, even one that fails a
    // funds check — seeing "₹4,20,000 vs ₹1,00,000 available" explains the
    // rejection better than a blank row does.
    final quantity = tryParseQuantity(quantityController.text) ?? 0;
    final orderValue = quantity > 0 ? OrderTicket.orderValue(quantity, quote.ltp) : zero;
    final error = submissionError ?? validation.error;
    final isBuy = side == OrderSide.buy;
    final sideColor = isBuy ? colors.up : colors.down;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _LtpCard(quote: quote),
        const SizedBox(height: 20),
        SegmentedButton<OrderSide>(
          segments: const [
            ButtonSegment(value: OrderSide.buy, label: Text('BUY'), icon: Icon(Icons.arrow_upward)),
            ButtonSegment(
              value: OrderSide.sell,
              label: Text('SELL'),
              icon: Icon(Icons.arrow_downward),
            ),
          ],
          selected: {side},
          onSelectionChanged: (selection) => onSideChanged(selection.first),
          style: SegmentedButton.styleFrom(
            selectedBackgroundColor: (isBuy ? colors.up : colors.down).withValues(alpha: 0.22),
            selectedForegroundColor: isBuy ? colors.up : colors.down,
          ),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: quantityController,
          onChanged: (_) => onQuantityChanged(),
          keyboardType: const TextInputType.numberWithOptions(signed: false, decimal: false),
          // Digits only at the keyboard level; the validator still rejects
          // fractional and non-positive input, because a hardware keyboard or
          // a paste can put anything in this field.
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(fontSize: 22, fontFeatures: AppTheme.tabular),
          decoration: InputDecoration(
            labelText: 'Quantity',
            helperText: isBuy ? 'Whole shares only' : 'You hold $quantityHeld share(s)',
            border: const OutlineInputBorder(),
            errorText: error,
            errorMaxLines: 3,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            for (final preset in const [1, 5, 10, 50, 100])
              ActionChip(
                label: Text('$preset'),
                onPressed: () {
                  quantityController.text = '$preset';
                  onQuantityChanged();
                },
              ),
          ],
        ),
        const SizedBox(height: 20),
        _SummaryTile(
          rows: [
            ('Order value', formatInr(orderValue), null),
            if (isBuy)
              ('Available balance', formatInr(walletBalance), null)
            else
              ('Quantity held', '$quantityHeld', null),
            if (isBuy)
              (
                'Balance after',
                formatInr(walletBalance - orderValue),
                (walletBalance - orderValue).isNegative ? colors.down : null,
              )
            else
              ('Proceeds', formatInr(orderValue), colors.up),
          ],
        ),
        const SizedBox(height: 24),
        SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: validation.isValid ? onSubmit : null,
            style: FilledButton.styleFrom(
              backgroundColor: sideColor,
              foregroundColor: colors.onFill(sideColor),
              disabledBackgroundColor: colors.faint,
            ),
            child: Text(
              '${side.label} ${quantity > 0 ? '$quantity ' : ''}${quote.symbol}'
              '${quantity > 0 ? ' · ${formatInr(orderValue)}' : ''}',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Market order — fills at the last traded price at the moment you submit.',
          textAlign: TextAlign.center,
          style: TextStyle(color: colors.subtle, fontSize: 14),
        ),
      ],
    );
  }
}

class _LtpCard extends StatelessWidget {
  const _LtpCard({required this.quote});

  final Quote quote;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final color = colors.forSign(quote.change.sign);
    return PriceFlash(
      quote: quote,
      borderRadius: BorderRadius.circular(12),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // The price takes what it needs and the day's move takes the
              // rest: on a narrow phone a four-digit price plus a signed
              // change is wider than the card, so the two cannot both be
              // laid out at their natural size.
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('LTP', style: TextStyle(color: colors.subtle, fontSize: 14)),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: TickerText(
                        formatInr(quote.ltp),
                        fontSize: 30,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  TickerText(
                    formatInr(quote.change, showSign: true),
                    color: color,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                  const SizedBox(height: 2),
                  TickerText(formatPercent(quote.changePercent), color: color, fontSize: 14),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({required this.rows});

  final List<(String, String, Color?)> rows;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: [
          for (final (label, value, color) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(color: colors.muted, fontSize: 15),
                    ),
                  ),
                  const SizedBox(width: 12),
                  TickerText(value, color: color),
                ],
              ),
            ),
        ],
      ),
    ),
  );
  }
}
