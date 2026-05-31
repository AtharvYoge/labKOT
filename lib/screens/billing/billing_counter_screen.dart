import 'package:flutter/material.dart';

import '../../models/billing/payment_method.dart';
import '../../models/order_model.dart';
import '../../models/restaurant_table.dart';
import '../../providers/order_provider.dart';
import '../../services/order_service.dart';
import '../../services/billing/billing_workflow_service.dart';
import '../../services/billing/printer_service.dart';
import '../../widgets/billing/bill_summary_card.dart';

/// Dedicated cashier experience for the billing counter role.
///
/// This screen is intentionally financial-focused and separate from waiter/kitchen UX.
class BillingCounterScreen extends StatelessWidget {
  const BillingCounterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final orderService = OrderProvider.of(context);

    return ListenableBuilder(
      listenable: orderService,
      builder: (context, _) {
        final billingTables = orderService.billingTables;

        final totalPendingAmount = billingTables
            .map((table) => orderService.activeOrderForTable(table.number))
            .whereType()
            .fold(0.0, (sum, order) => sum + order.finalTotal());

        return Scaffold(
          appBar: AppBar(
            title: const Text('Billing Counter'),
            actions: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Center(
                  child: Text('${billingTables.length} pending'),
                ),
              ),
            ],
          ),
          body: billingTables.isEmpty
              ? const Center(
                  child: Text(
                    'No requested bills in queue',
                    style: TextStyle(fontSize: 18),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  itemCount: billingTables.length,
                  itemBuilder: (context, index) {
                    final table = billingTables[index];
                    final order =
                        orderService.activeOrderForTable(table.number);
                    if (order == null) return const SizedBox.shrink();

                    return BillSummaryCard(
                      table: table,
                      order: order,
                      onPrintBill: (method) =>
                          _printBill(context, table, order, method),
                      onMarkPaid: (method) =>
                          _completePayment(context, table, orderService, method),
                    );
                  },
                ),
          bottomNavigationBar: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: const Border(top: BorderSide(color: Colors.black12)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Pending Total: \$${totalPendingAmount.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _completePayment(
    BuildContext context,
    RestaurantTable table,
    OrderService orderService,
    PaymentMethod paymentMethod,
  ) async {
    if (!BillingWorkflowService.canMarkPaid(table.status)) return;
    final messenger = ScaffoldMessenger.of(context);

    await BillingWorkflowService.markPaid(
      orderService,
      table.number,
      paymentMethod: paymentMethod.name,
    );
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Table ${table.number} paid via ${paymentMethod.label}. Table is now Available.',
        ),
      ),
    );
  }

  void _printBill(
    BuildContext context,
    RestaurantTable table,
    OrderModel order,
    PaymentMethod paymentMethod,
  ) {
    final receipt = PrinterService().print(
      table: table,
      order: order,
      paymentMethod: paymentMethod,
    );

    final preview = receipt.split('\n').take(4).join(' ');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Print simulated: $preview...'),
        duration: const Duration(seconds: 2),
      ),
    );
  }
}
