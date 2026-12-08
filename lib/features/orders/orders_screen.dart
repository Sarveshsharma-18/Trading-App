import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/money.dart';
import '../../data/models/order.dart';
import '../../domain/portfolio_controller.dart';
import '../ticket/order_ticket_screen.dart';

/// Persisted order history, newest first.
class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final orders = context.watch<PortfolioController>().orders;

    return Scaffold(
      appBar: AppBar(title: const Text('Orders')),
      body: orders.isEmpty
          ? const _EmptyOrders()
          : DecoratedBox(
              decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface),
              child: ListView.separated(
                itemCount: orders.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) => _OrderTile(order: orders[index]),
              ),
            ),
    );
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({required this.order});

  final OrderRecord order;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isBuy = order.side == OrderSide.buy;
    final color = isBuy ? colors.up : colors.down;

    return ListTile(
      onTap: () =>
          Navigator.of(context).push(OrderTicketScreen.route(symbol: order.symbol)),
      leading: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          order.side.label,
          style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ),
      title: Text(order.symbol, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(
        '${order.quantity} × ${formatInr(order.price)}  ·  '
        '${DateFormat('dd MMM, HH:mm:ss').format(order.placedAt)}',
        style: const TextStyle(fontSize: 13, fontFeatures: AppTheme.tabular),
      ),
      trailing: Text(
        formatInr(order.value.asMoney),
        style: const TextStyle(fontFeatures: AppTheme.tabular, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _EmptyOrders extends StatelessWidget {
  const _EmptyOrders();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.receipt_long_outlined, size: 48, color: colors.faint),
        SizedBox(height: 12),
        Text('No orders yet', style: TextStyle(color: colors.muted)),
        SizedBox(height: 4),
        Text(
          'Filled orders are recorded here and survive a restart.',
          style: TextStyle(color: colors.faint, fontSize: 14),
        ),
      ],
    ),
  );
  }
}
