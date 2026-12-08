import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/app_theme.dart';
import '../../core/money.dart';
import '../../data/models/order.dart';
import '../../data/models/stock.dart';

/// Shown after an order fills.
///
/// It reports the price the order actually filled at, which may differ from
/// the price on the ticket a moment earlier — that is the honest thing to show
/// for a market order, and it is the number the wallet was debited by.
class OrderConfirmationScreen extends StatelessWidget {
  const OrderConfirmationScreen({super.key, required this.order, required this.balanceAfter});

  final OrderRecord order;
  final Decimal balanceAfter;

  static Route<void> route({required OrderRecord order, required Decimal balanceAfter}) =>
      MaterialPageRoute(
        builder: (_) => OrderConfirmationScreen(order: order, balanceAfter: balanceAfter),
      );

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isBuy = order.side == OrderSide.buy;
    final color = isBuy ? colors.up : colors.down;

    return Scaffold(
      appBar: AppBar(title: const Text('Order confirmation')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SizedBox(height: 8),
          Center(
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.check_rounded, size: 40, color: color),
                ),
                const SizedBox(height: 16),
                Text(
                  '${order.side.label} order filled',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  '${order.quantity} × ${order.symbol} @ ${formatInr(order.price)}',
                  style: TextStyle(color: colors.muted, fontFeatures: AppTheme.tabular),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  _row(context, 'Stock', '${order.symbol} · ${kStockBySymbol[order.symbol]!.name}'),
                  _row(context, 'Side', order.side.label),
                  _row(context, 'Quantity', '${order.quantity}'),
                  _row(context, 'Fill price', formatInr(order.price)),
                  _row(context, 'Order value', formatInr(order.value.asMoney)),
                  _row(context, 'Wallet balance', formatInr(balanceAfter)),
                  _row(context, 'Order ID', order.id),
                  _row(context, 'Placed at', DateFormat('dd MMM yyyy, HH:mm:ss').format(order.placedAt)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(color: AppColors.of(context).muted, fontSize: 15),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(fontFeatures: AppTheme.tabular, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    ),
  );
}
