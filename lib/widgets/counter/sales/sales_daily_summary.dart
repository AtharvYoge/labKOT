import 'package:flutter/material.dart';

import '../../../models/sales/sales_analytics.dart';
import '../../../utils/currency_formatter.dart';
import '../dashboard/dashboard_panel.dart';

/// Dense metrics for the selected calendar day.
class SalesDailySummary extends StatelessWidget {
  const SalesDailySummary({
    super.key,
    required this.summary,
    required this.selectedDate,
  });

  final DailySalesSummary summary;
  final DateTime selectedDate;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final dateLabel =
        '${selectedDate.day.toString().padLeft(2, '0')}/'
        '${selectedDate.month.toString().padLeft(2, '0')}/'
        '${selectedDate.year}';

    return DashboardPanel(
      title: 'Daily Summary',
      trailing: Text(
        dateLabel,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
      child: summary.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'No sales recorded.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            )
          : Column(
              children: [
                _row(
                  context,
                  'Revenue',
                  CurrencyFormatter.format(summary.revenue),
                  emphasize: true,
                ),
                _row(context, 'Orders', '${summary.orderCount}'),
                _row(
                  context,
                  'Average Bill',
                  CurrencyFormatter.format(summary.averageBill),
                ),
                _row(
                  context,
                  'Highest Bill',
                  CurrencyFormatter.format(summary.highestBill),
                ),
                _row(
                  context,
                  'Lowest Bill',
                  CurrencyFormatter.format(summary.lowestBill),
                ),
                const Divider(height: 20),
                _row(
                  context,
                  'Subtotal',
                  CurrencyFormatter.format(summary.subtotal),
                ),
                _row(
                  context,
                  'Tax Collected',
                  CurrencyFormatter.format(summary.taxCollected),
                ),
                _row(
                  context,
                  'Grand Total',
                  CurrencyFormatter.format(summary.revenue),
                  emphasize: true,
                ),
              ],
            ),
    );
  }

  Widget _row(
    BuildContext context,
    String label,
    String value, {
    bool emphasize = false,
  }) {
    final style = emphasize
        ? Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)
        : Theme.of(context).textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Text(value, style: style),
        ],
      ),
    );
  }
}
