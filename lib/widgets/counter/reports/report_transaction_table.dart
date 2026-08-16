import 'package:flutter/material.dart';

import '../../../models/sale.dart';
import '../../../utils/currency_formatter.dart';
import '../../../utils/date_time_formatter.dart';
import '../../../utils/payment_method_label.dart';
import '../dashboard/dashboard_panel.dart';

/// Read-only transaction table for the active report (time-sortable).
class ReportTransactionTable extends StatelessWidget {
  const ReportTransactionTable({
    super.key,
    required this.sales,
    required this.ascending,
    required this.onToggleSort,
  });

  final List<Sale> sales;
  final bool ascending;
  final VoidCallback onToggleSort;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final sorted = List<Sale>.from(sales)
      ..sort(
        (a, b) => ascending
            ? a.paidAt.compareTo(b.paidAt)
            : b.paidAt.compareTo(a.paidAt),
      );

    return DashboardPanel(
      title: 'Transactions',
      trailing: TextButton.icon(
        onPressed: sales.isEmpty ? null : onToggleSort,
        icon: Icon(
          ascending ? Icons.arrow_upward : Icons.arrow_downward,
          size: 16,
        ),
        label: const Text('Time'),
      ),
      child: sales.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'No sales found for selected period.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            )
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 640),
                child: DataTable(
                  headingRowHeight: 36,
                  dataRowMinHeight: 36,
                  dataRowMaxHeight: 40,
                  columns: const [
                    DataColumn(label: Text('Time')),
                    DataColumn(label: Text('Table')),
                    DataColumn(label: Text('Payment')),
                    DataColumn(label: Text('Subtotal'), numeric: true),
                    DataColumn(label: Text('Tax'), numeric: true),
                    DataColumn(label: Text('Grand Total'), numeric: true),
                  ],
                  rows: [
                    for (final sale in sorted)
                      DataRow(
                        cells: [
                          DataCell(
                            Text(DateTimeFormatter.to12HourTime(sale.paidAt)),
                          ),
                          DataCell(Text('${sale.tableNumber}')),
                          DataCell(
                            Text(paymentMethodLabel(sale.paymentMethod)),
                          ),
                          DataCell(
                            Text(CurrencyFormatter.format(sale.subtotal)),
                          ),
                          DataCell(
                            Text(CurrencyFormatter.format(sale.taxAmount)),
                          ),
                          DataCell(
                            Text(
                              CurrencyFormatter.format(sale.grandTotal),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}
