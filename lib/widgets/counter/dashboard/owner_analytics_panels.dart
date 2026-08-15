import 'package:flutter/material.dart';

import '../../../models/owner/owner_analytics_snapshot.dart';
import '../../../utils/currency_formatter.dart';
import 'dashboard_panel.dart';
import 'operations_kpi_card.dart';

/// Sales KPI strip for owner Runtime (`dashboard.sales`).
class OwnerSalesKpiRow extends StatelessWidget {
  const OwnerSalesKpiRow({
    super.key,
    required this.analytics,
    required this.columns,
  });

  final OwnerAnalyticsSnapshot analytics;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final today = analytics.today;
    final range = analytics.range;
    final cards = [
      OperationsKpiCard(
        label: "Today's Revenue",
        value: CurrencyFormatter.format(today.revenue),
        caption: today.isEmpty
            ? 'No sales yet'
            : '${today.orderCount} tickets',
        accent: Colors.teal.shade700,
      ),
      OperationsKpiCard(
        label: analytics.presetLabel,
        value: CurrencyFormatter.format(range.revenue),
        caption: range.isEmpty
            ? 'No sales in range'
            : '${range.orderCount} tickets',
        accent: Theme.of(context).colorScheme.primary,
      ),
      OperationsKpiCard(
        label: 'Tax Collected',
        value: CurrencyFormatter.format(today.taxCollected),
        caption: 'Today',
        accent: Colors.indigo.shade600,
      ),
      OperationsKpiCard(
        label: 'Tickets Today',
        value: '${today.orderCount}',
        caption: today.isEmpty ? 'Quiet day' : 'Completed',
        accent: Colors.deepOrange.shade700,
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

/// Average bill panel (`dashboard.avgBill`).
class OwnerAvgBillPanel extends StatelessWidget {
  const OwnerAvgBillPanel({
    super.key,
    required this.analytics,
    this.title = 'Average Bill',
  });

  final OwnerAnalyticsSnapshot analytics;
  final String title;

  @override
  Widget build(BuildContext context) {
    final today = analytics.today;
    final range = analytics.range;
    return DashboardPanel(
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            CurrencyFormatter.format(today.averageBill),
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            'Today · ${today.orderCount} tickets',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const Divider(height: 20),
          Text(
            '${analytics.presetLabel}: '
            '${CurrencyFormatter.format(range.averageBill)}',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

/// Transaction volume panel (`dashboard.transactions`).
class OwnerTransactionsPanel extends StatelessWidget {
  const OwnerTransactionsPanel({
    super.key,
    required this.analytics,
    this.title = 'Transactions',
  });

  final OwnerAnalyticsSnapshot analytics;
  final String title;

  @override
  Widget build(BuildContext context) {
    return DashboardPanel(
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${analytics.recentTransactionCount}',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            analytics.presetLabel,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const Divider(height: 20),
          Text(
            'Revenue ${CurrencyFormatter.format(analytics.range.revenue)}',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

/// Payment mix panel (`dashboard.paymentMethods`).
class OwnerPaymentMethodsPanel extends StatelessWidget {
  const OwnerPaymentMethodsPanel({
    super.key,
    required this.analytics,
    this.title = 'Payment Methods',
  });

  final OwnerAnalyticsSnapshot analytics;
  final String title;

  @override
  Widget build(BuildContext context) {
    final rows = analytics.paymentBreakdown;
    final colorScheme = Theme.of(context).colorScheme;
    return DashboardPanel(
      title: title,
      trailing: Text(
        analytics.presetLabel,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
      ),
      child: rows.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  'No payments in range.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                ),
              ),
            )
          : Column(
              children: [
                for (final row in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            row.method,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                        Text(
                          '${row.percentage.toStringAsFixed(0)}%',
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          CurrencyFormatter.format(row.revenue),
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}
