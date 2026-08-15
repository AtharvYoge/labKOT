import 'package:flutter/material.dart';

import '../../../utils/date_time_formatter.dart';
import 'dashboard_panel.dart';

/// Live kitchen counts from active kitchen-queue orders.
class KitchenOperationsPanel extends StatelessWidget {
  const KitchenOperationsPanel({
    super.key,
    required this.newCount,
    required this.preparingCount,
    required this.readyCount,
    required this.longestWait,
    this.title = 'Kitchen',
  });

  final int newCount;
  final int preparingCount;
  final int readyCount;
  final Duration? longestWait;
  final String title;

  int get total => newCount + preparingCount + readyCount;

  @override
  Widget build(BuildContext context) {
    return DashboardPanel(
      title: title,
      trailing: Text(
        '$total active',
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      ),
      child: total == 0
          ? Text(
              'No active kitchen orders',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            )
          : Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _KitchenMetric(
                        label: 'New',
                        value: '$newCount',
                        color: Colors.blue,
                      ),
                    ),
                    Expanded(
                      child: _KitchenMetric(
                        label: 'Preparing',
                        value: '$preparingCount',
                        color: Colors.orange,
                      ),
                    ),
                    Expanded(
                      child: _KitchenMetric(
                        label: 'Ready',
                        value: '$readyCount',
                        color: Colors.green,
                      ),
                    ),
                  ],
                ),
                if (longestWait != null) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Longest wait · ${DateTimeFormatter.formatDurationShort(longestWait!)}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class _KitchenMetric extends StatelessWidget {
  const _KitchenMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: color,
              ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}
