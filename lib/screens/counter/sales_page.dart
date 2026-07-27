import 'package:flutter/material.dart';

import '../../models/order_status.dart';
import '../../providers/order_provider.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/date_time_formatter.dart';

/// Read-only view of current session orders (no schema / API changes).
class SalesPage extends StatelessWidget {
  const SalesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final orderService = OrderProvider.of(context);

    return ListenableBuilder(
      listenable: orderService,
      builder: (context, _) {
        final orders = orderService.sortedOrders;
        final sessionTotal = orders.fold<double>(
          0,
          (sum, order) => sum + order.finalTotal(),
        );

        if (orders.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.point_of_sale_outlined,
                  size: 56,
                  color: Theme.of(context)
                      .colorScheme
                      .onSurfaceVariant
                      .withValues(alpha: 0.5),
                ),
                const SizedBox(height: 12),
                Text(
                  'No orders in the current session',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
          );
        }

        return Column(
          children: [
            Material(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                child: Row(
                  children: [
                    Text(
                      '${orders.length} order${orders.length == 1 ? '' : 's'}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const Spacer(),
                    Text(
                      'Session total: ${CurrencyFormatter.format(sessionTotal)}',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: orders.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final order = orders[index];
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        child: Text('${order.tableNumber}'),
                      ),
                      title: Text('Table ${order.tableNumber}'),
                      subtitle: Text(
                        '${order.orderStatus.label} · '
                        '${DateTimeFormatter.toDateAndTime(order.timestamp)} · '
                        '${order.items.length} item${order.items.length == 1 ? '' : 's'}',
                      ),
                      trailing: Text(
                        order.formattedFinalTotal(),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
