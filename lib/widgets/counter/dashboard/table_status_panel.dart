import 'package:flutter/material.dart';

import '../../../models/table_status.dart';
import 'dashboard_panel.dart';

/// Floor counts + segmented load bar from live [TableStatus] distribution.
class TableStatusPanel extends StatelessWidget {
  const TableStatusPanel({
    super.key,
    required this.statusCounts,
    required this.totalTables,
    required this.activeTables,
    this.title = 'Restaurant Floor',
  });

  final Map<TableStatus, int> statusCounts;
  final int totalTables;
  final int activeTables;
  final String title;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return DashboardPanel(
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'Total $totalTables',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
              ),
              const Spacer(),
              Text(
                'Active $activeTables',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _StatusSegmentBar(
            statusCounts: statusCounts,
            totalTables: totalTables,
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final status in TableStatus.values)
                _StatusCountChip(
                  status: status,
                  count: statusCounts[status] ?? 0,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusSegmentBar extends StatelessWidget {
  const _StatusSegmentBar({
    required this.statusCounts,
    required this.totalTables,
  });

  final Map<TableStatus, int> statusCounts;
  final int totalTables;

  @override
  Widget build(BuildContext context) {
    if (totalTables <= 0) {
      return Container(
        height: 12,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(6),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 12,
        child: Row(
          children: [
            for (final status in TableStatus.values)
              if ((statusCounts[status] ?? 0) > 0)
                Expanded(
                  flex: statusCounts[status]!,
                  child: ColoredBox(color: status.color),
                ),
          ],
        ),
      ),
    );
  }
}

class _StatusCountChip extends StatelessWidget {
  const _StatusCountChip({
    required this.status,
    required this.count,
  });

  final TableStatus status;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: status.color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${status.label}  $count',
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ],
      ),
    );
  }
}
