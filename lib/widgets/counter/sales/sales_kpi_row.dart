import 'package:flutter/material.dart';

import '../../../utils/currency_formatter.dart';
import '../dashboard/operations_kpi_card.dart';

/// Today's ledger KPIs (always today, independent of calendar selection).
class SalesKpiRow extends StatelessWidget {
  const SalesKpiRow({
    super.key,
    required this.revenue,
    required this.orderCount,
    required this.averageBill,
    required this.highestBill,
    required this.columns,
  });

  final double revenue;
  final int orderCount;
  final double averageBill;
  final double highestBill;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final cards = [
      OperationsKpiCard(
        label: "Today's Revenue",
        value: CurrencyFormatter.format(revenue),
        caption: orderCount == 0 ? 'No sales yet' : null,
      ),
      OperationsKpiCard(
        label: "Today's Orders",
        value: '$orderCount',
        caption: orderCount == 1 ? 'completed sale' : 'completed sales',
      ),
      OperationsKpiCard(
        label: 'Average Bill',
        value: orderCount == 0
            ? CurrencyFormatter.format(0)
            : CurrencyFormatter.format(averageBill),
      ),
      OperationsKpiCard(
        label: 'Highest Bill Today',
        value: CurrencyFormatter.format(highestBill),
      ),
    ];

    if (columns >= 4) {
      return Row(
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            Expanded(child: cards[i]),
          ],
        ],
      );
    }
    if (columns == 2) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: cards[0]),
              const SizedBox(width: 12),
              Expanded(child: cards[1]),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: cards[2]),
              const SizedBox(width: 12),
              Expanded(child: cards[3]),
            ],
          ),
        ],
      );
    }
    return Column(
      children: [
        for (var i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          cards[i],
        ],
      ],
    );
  }
}
