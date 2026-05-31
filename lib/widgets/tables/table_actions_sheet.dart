import 'package:flutter/material.dart';

import '../../models/restaurant_table.dart';
import '../../models/table_status.dart';
import '../../services/order_service.dart';
import '../../services/waiter_workflow.dart';

/// Waiter actions for a table based on its current lifecycle state.
class TableActionsSheet extends StatelessWidget {
  const TableActionsSheet({
    super.key,
    required this.table,
    required this.orderService,
    required this.onOpenMenu,
  });

  final RestaurantTable table;
  final OrderService orderService;
  final VoidCallback onOpenMenu;

  static Future<void> show(
    BuildContext context, {
    required RestaurantTable table,
    required OrderService orderService,
    required VoidCallback onOpenMenu,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      builder: (_) => TableActionsSheet(
        table: table,
        orderService: orderService,
        onOpenMenu: onOpenMenu,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Table ${table.number} — ${table.status.label}',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 16),
            if (WaiterWorkflow.canMarkFoodDelivered(table.status))
              FilledButton.icon(
                onPressed: () {
                  WaiterWorkflow.markFoodDelivered(
                    orderService,
                    table.number,
                  );
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Table marked as Dining')),
                  );
                },
                icon: const Icon(Icons.restaurant),
                label: const Text('Food Delivered (Dining)'),
              ),
            if (WaiterWorkflow.canRequestBill(table.status)) ...[
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () {
                  WaiterWorkflow.markBillRequested(
                    orderService,
                    table.number,
                  );
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Bill requested — Billing')),
                  );
                },
                icon: const Icon(Icons.receipt),
                label: const Text('Request Bill'),
              ),
            ],
            if (table.status != TableStatus.billing) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  onOpenMenu();
                },
                icon: const Icon(Icons.menu_book),
                label: const Text('Open Menu'),
              ),
            ],
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }
}
