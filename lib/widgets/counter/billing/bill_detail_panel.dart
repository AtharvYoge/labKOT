import 'package:flutter/material.dart';

import '../../../models/billing/payment_method.dart';
import '../../../models/order_model.dart';
import '../../../models/restaurant_table.dart';
import '../../../services/configuration/configuration_service.dart';
import '../../../utils/date_time_formatter.dart';
import 'billing_action_bar.dart';
import 'billing_empty_state.dart';
import 'bill_items_table.dart';
import 'bill_totals_section.dart';
import 'payment_method_selector.dart';

/// Right-pane bill workspace: header, items, totals, payment, actions.
class BillDetailPanel extends StatelessWidget {
  const BillDetailPanel({
    super.key,
    required this.table,
    required this.order,
    required this.paymentMethod,
    required this.onPaymentMethodChanged,
    required this.onPrint,
    required this.onMarkPaid,
    this.gstRate,
    this.isPaying = false,
    this.showBack = false,
    this.onBack,
  });

  final RestaurantTable? table;
  final OrderModel? order;
  final PaymentMethod paymentMethod;
  final ValueChanged<PaymentMethod> onPaymentMethodChanged;
  final VoidCallback onPrint;
  final VoidCallback onMarkPaid;
  final double? gstRate;
  final bool isPaying;
  final bool showBack;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final table = this.table;
    final order = this.order;
    if (table == null || order == null) {
      return const BillingEmptyState.noSelection();
    }

    final colorScheme = Theme.of(context).colorScheme;
    final hasActions = !isPaying;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
          child: Row(
            children: [
              if (showBack) ...[
                IconButton(
                  tooltip: 'Back to queue',
                  onPressed: onBack,
                  icon: const Icon(Icons.arrow_back),
                ),
                const SizedBox(width: 4),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${ConfigurationService.instance.entities.label('table')} ${table.number}',
                      style:
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        'Order ${order.orderId}',
                        DateTimeFormatter.toDateAndTime(order.timestamp),
                        if (order.billRequestedAt != null)
                          'Bill ${DateTimeFormatter.to12HourTime(order.billRequestedAt!)}',
                      ].join(' · '),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: colorScheme.outlineVariant),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                BillItemsTable(order: order),
                const SizedBox(height: 8),
                BillTotalsSection(order: order, gstRate: gstRate),
                const SizedBox(height: 24),
                PaymentMethodSelector(
                  selected: paymentMethod,
                  enabled: hasActions,
                  onChanged: onPaymentMethodChanged,
                ),
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          decoration: BoxDecoration(
            color: colorScheme.surface,
            border: Border(
              top: BorderSide(color: colorScheme.outlineVariant),
            ),
          ),
          child: BillingActionBar(
            onPrint: onPrint,
            onMarkPaid: onMarkPaid,
            printEnabled: hasActions,
            payEnabled: hasActions,
            isPaying: isPaying,
          ),
        ),
      ],
    );
  }
}
