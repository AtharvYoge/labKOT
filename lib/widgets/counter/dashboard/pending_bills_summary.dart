import 'package:flutter/material.dart';

import '../../../models/restaurant_table.dart';
import '../../../utils/currency_formatter.dart';
import 'dashboard_panel.dart';

/// Compact pending-bills summary with navigation to Billing.
class PendingBillsSummary extends StatelessWidget {
  const PendingBillsSummary({
    super.key,
    required this.pendingCount,
    required this.pendingAmount,
    this.oldestTable,
    this.onOpenBilling,
    this.title = 'Pending Bills',
    this.tableLabel = 'Table',
  });

  final int pendingCount;
  final double pendingAmount;
  final RestaurantTable? oldestTable;
  final VoidCallback? onOpenBilling;
  final String title;
  final String tableLabel;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return DashboardPanel(
      title: title,
      trailing: onOpenBilling == null
          ? null
          : TextButton(
              onPressed: onOpenBilling,
              child: const Text('Open Billing'),
            ),
      child: pendingCount == 0
          ? Text(
              'No bills waiting',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '$pendingCount',
                      style:
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: Colors.purple.shade700,
                              ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'pending',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                    ),
                    const Spacer(),
                    Text(
                      CurrencyFormatter.format(pendingAmount),
                      style:
                          Theme.of(context).textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                    ),
                  ],
                ),
                if (oldestTable != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Oldest · $tableLabel ${oldestTable!.number}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ],
            ),
    );
  }
}
