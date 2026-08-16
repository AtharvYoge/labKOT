import 'package:flutter/material.dart';

import '../../../utils/currency_formatter.dart';
import '../../../utils/operations_snapshot.dart';
import 'operations_kpi_card.dart';

/// KPI strip used by Dashboard Runtime (`dashboard.revenue` / `kpi_row`).
class DashboardKpiRow extends StatelessWidget {
  const DashboardKpiRow({
    super.key,
    required this.snapshot,
    required this.columns,
    this.onOpenBilling,
    this.orderLabel = 'Orders',
    this.tableLabel = 'Tables',
    this.billLabel = 'Bills',
  });

  final OperationsSnapshot snapshot;
  final int columns;
  final VoidCallback? onOpenBilling;
  final String orderLabel;
  final String tableLabel;
  final String billLabel;

  @override
  Widget build(BuildContext context) {
    final cards = [
      OperationsKpiCard(
        label: 'Active $orderLabel',
        value: '${snapshot.activeOrders}',
        caption: 'Open tickets now',
        accent: Colors.deepOrange.shade700,
      ),
      OperationsKpiCard(
        label: 'Active $tableLabel',
        value: '${snapshot.activeTables}',
        caption: 'of ${snapshot.totalTables} total',
        accent: Colors.teal.shade700,
      ),
      OperationsKpiCard(
        label: 'Pending $billLabel',
        value: '${snapshot.pendingBills}',
        caption: snapshot.pendingBills == 0
            ? 'Queue clear'
            : 'Awaiting payment',
        accent: Colors.purple.shade700,
        onTap: onOpenBilling,
      ),
      OperationsKpiCard(
        label: 'Pending Amount',
        value: CurrencyFormatter.format(snapshot.pendingAmount),
        caption: 'Live billing queue',
        accent: Theme.of(context).colorScheme.primary,
        onTap: onOpenBilling,
      ),
    ];

    if (columns == 1) {
      return Column(
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            cards[i],
          ],
        ],
      );
    }

    return GridView.count(
      crossAxisCount: columns,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: columns >= 4 ? 2.4 : 2.1,
      children: cards,
    );
  }
}
