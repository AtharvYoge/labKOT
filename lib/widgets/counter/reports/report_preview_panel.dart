import 'package:flutter/material.dart';

import '../../../models/reports/sales_report.dart';
import '../../../utils/currency_formatter.dart';
import '../../../utils/payment_method_label.dart';
import '../dashboard/dashboard_panel.dart';

/// Closing summary + payment/daily breakdown for the active report.
class ReportPreviewPanel extends StatelessWidget {
  const ReportPreviewPanel({super.key, required this.report});

  final SalesReport? report;

  @override
  Widget build(BuildContext context) {
    if (report == null) {
      return const DashboardPanel(
        title: 'Report Preview',
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Center(child: Text('Select a report to preview.')),
        ),
      );
    }

    if (report!.isEmpty) {
      return DashboardPanel(
        title: 'Report Preview',
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: Center(
            child: Text(
              'No sales found for selected period.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
    }

    final s = report!.summary;
    final colorScheme = Theme.of(context).colorScheme;

    return DashboardPanel(
      title: 'Report Preview',
      trailing: Text(
        report!.preset.label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w700,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Daily Closing Report',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          _kv(context, 'Opening Date', s.fromDate),
          _kv(context, 'Closing Date', s.toDate),
          _kv(
            context,
            'Revenue',
            CurrencyFormatter.format(s.revenue),
            emphasize: true,
          ),
          _kv(context, 'Transactions', '${s.orderCount}'),
          _kv(context, 'Average Bill', CurrencyFormatter.format(s.averageBill)),
          _kv(
            context,
            'Cash',
            CurrencyFormatter.format(report!.revenueForMethod('cash')),
          ),
          _kv(
            context,
            'UPI',
            CurrencyFormatter.format(report!.revenueForMethod('upi')),
          ),
          _kv(
            context,
            'Card',
            CurrencyFormatter.format(report!.revenueForMethod('card')),
          ),
          const Divider(height: 20),
          _kv(context, 'Subtotal', CurrencyFormatter.format(s.subtotal)),
          _kv(context, 'Tax', CurrencyFormatter.format(s.taxCollected)),
          _kv(
            context,
            'Grand Total',
            CurrencyFormatter.format(s.revenue),
            emphasize: true,
          ),
          const SizedBox(height: 16),
          Text(
            'Payment Breakdown',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          for (final p in report!.paymentBreakdown)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(child: Text(paymentMethodLabel(p.method))),
                  Text(
                    '${CurrencyFormatter.format(p.revenue)} · '
                    '${p.percentage.toStringAsFixed(0)}% · '
                    '${p.transactionCount} txn',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          if (report!.dailyBreakdown.length > 1) ...[
            const SizedBox(height: 16),
            Text(
              'Daily Breakdown',
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (final d in report!.dailyBreakdown)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(child: Text(d.paidDate)),
                    Text('${d.orderCount} orders'),
                    const SizedBox(width: 16),
                    Text(CurrencyFormatter.format(d.revenue)),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _kv(
    BuildContext context,
    String label,
    String value, {
    bool emphasize = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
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
          Text(
            value,
            style: emphasize
                ? Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)
                : Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
