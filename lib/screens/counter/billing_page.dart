import 'package:flutter/material.dart';

import '../../models/billing/payment_method.dart';
import '../../models/order_model.dart';
import '../../models/restaurant_table.dart';
import '../../providers/order_provider.dart';
import '../../services/billing/billing_workflow_service.dart';
import '../../services/billing/printer_service.dart';
import '../../services/order_service.dart';
import '../../widgets/billing/bill_summary_card.dart';
import '../../widgets/counter/pending_total_bar.dart';

/// Billing queue content for LabKOT Counter.
///
/// Preserves the original cashier workflow: print (simulated) + mark paid.
/// Presentation only — uses existing [BillingWorkflowService] / [PrinterService].
class BillingPage extends StatelessWidget {
  const BillingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final orderService = OrderProvider.of(context);

    return ListenableBuilder(
      listenable: orderService,
      builder: (context, _) {
        final billingTables = orderService.billingTables;
        final totalPendingAmount = billingTables
            .map((table) => orderService.activeOrderForTable(table.number))
            .whereType<OrderModel>()
            .fold(0.0, (sum, order) => sum + order.finalTotal());

        return Column(
          children: [
            Expanded(
              child: billingTables.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.receipt_long_outlined,
                            size: 56,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant
                                .withValues(alpha: 0.5),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No requested bills in queue',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Tables appear here when a waiter requests the bill.',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                      itemCount: billingTables.length,
                      itemBuilder: (context, index) {
                        final table = billingTables[index];
                        final order =
                            orderService.activeOrderForTable(table.number);
                        if (order == null) return const SizedBox.shrink();

                        return Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 720),
                            child: BillSummaryCard(
                              table: table,
                              order: order,
                              onPrintBill: (method) =>
                                  _printBill(context, table, order, method),
                              onMarkPaid: (method) => _completePayment(
                                context,
                                table,
                                orderService,
                                method,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
            PendingTotalBar(
              pendingCount: billingTables.length,
              totalAmount: totalPendingAmount,
            ),
          ],
        );
      },
    );
  }

  Future<void> _completePayment(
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
