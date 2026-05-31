import 'package:flutter/material.dart';

import '../../models/order_model.dart';
import '../../models/restaurant_table.dart';
import '../../models/table_status.dart';
import '../../models/billing/payment_method.dart';
import '../../models/billing/payment_status.dart';
import '../../utils/date_time_formatter.dart';

/// Expandable billing card with detailed line items and totals.
class BillSummaryCard extends StatefulWidget {
  const BillSummaryCard({
    super.key,
    required this.table,
    required this.order,
    required this.onPrintBill,
    required this.onMarkPaid,
    this.initialPaymentMethod = PaymentMethod.cash,
    this.gstRate = 0.05,
  });

  final RestaurantTable table;
  final OrderModel order;
  final ValueChanged<PaymentMethod> onPrintBill;
  final ValueChanged<PaymentMethod> onMarkPaid;
  final PaymentMethod initialPaymentMethod;
  final double gstRate;

  @override
  State<BillSummaryCard> createState() => _BillSummaryCardState();
}

class _BillSummaryCardState extends State<BillSummaryCard> {
  late PaymentMethod _paymentMethod;

  @override
  void initState() {
    super.initState();
    _paymentMethod = widget.initialPaymentMethod;
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final table = widget.table;
    final diningDuration = order.diningDuration(DateTime.now());
    const paymentStatus = PaymentStatus.pending;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        leading: CircleAvatar(
          backgroundColor: table.status.color,
          child: Text(
            '${table.number}',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
        title: Text('Table ${table.number}'),
        subtitle: Text(
          '${paymentStatus.label} • Total ${order.formattedFinalTotal(rate: widget.gstRate)}',
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          ...order.items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Expanded(child: Text(item.name)),
                  Text('x${item.quantity}'),
                  const SizedBox(width: 12),
                  Text('\$${item.lineTotal.toStringAsFixed(2)}'),
                ],
              ),
            ),
          ),
          const Divider(),
          _line('Subtotal', order.formattedTotal),
          _line(
            'GST (${(widget.gstRate * 100).toStringAsFixed(0)}%)',
            order.formattedGst(rate: widget.gstRate),
          ),
          _line(
            'Final Total',
            order.formattedFinalTotal(rate: widget.gstRate),
            isBold: true,
          ),
          const SizedBox(height: 8),
          _line('Order Time', DateTimeFormatter.toDateAndTime(order.timestamp)),
          if (order.billRequestedAt != null)
            _line('Bill Requested', DateTimeFormatter.toDateAndTime(order.billRequestedAt!)),
          if (diningDuration != null)
            _line('Dining Duration', DateTimeFormatter.formatDurationShort(diningDuration)),
          const SizedBox(height: 8),
          Row(
            children: [
              const Text('Payment Method:'),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButton<PaymentMethod>(
                  isExpanded: true,
                  value: _paymentMethod,
                  onChanged: (method) {
                    if (method == null) return;
                    setState(() => _paymentMethod = method);
                  },
                  items: PaymentMethod.values
                      .map(
                        (method) => DropdownMenuItem<PaymentMethod>(
                          value: method,
                          child: Text(method.label),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton.icon(
                onPressed: () => widget.onPrintBill(_paymentMethod),
                icon: const Icon(Icons.print),
                label: const Text('Print Bill'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () => widget.onMarkPaid(_paymentMethod),
                child: const Text('Mark Paid'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _line(String label, String value, {bool isBold = false}) {
    final style = TextStyle(fontWeight: isBold ? FontWeight.bold : FontWeight.normal);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: style),
        ],
      ),
    );
  }
}
