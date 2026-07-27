import 'package:flutter/material.dart';

import '../../../utils/operations_snapshot.dart';
import 'dashboard_panel.dart';

/// Actionable operational alerts derived from live floor/kitchen/billing state.
class AttentionPanel extends StatelessWidget {
  const AttentionPanel({
    super.key,
    required this.items,
  });

  final List<AttentionItem> items;

  @override
  Widget build(BuildContext context) {
    return DashboardPanel(
      title: 'Needs Attention',
      child: items.isEmpty
          ? Text(
              'All caught up',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            )
          : Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  _AttentionRow(item: items[i]),
                ],
              ],
            ),
    );
  }
}

class _AttentionRow extends StatelessWidget {
  const _AttentionRow({required this.item});

  final AttentionItem item;

  Color get _color {
    switch (item.severity) {
      case AttentionSeverity.urgent:
        return Colors.red.shade700;
      case AttentionSeverity.warning:
        return Colors.orange.shade800;
      case AttentionSeverity.info:
        return Colors.blue.shade700;
    }
  }

  IconData get _icon {
    switch (item.severity) {
      case AttentionSeverity.urgent:
        return Icons.priority_high;
      case AttentionSeverity.warning:
        return Icons.schedule;
      case AttentionSeverity.info:
        return Icons.info_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(_icon, size: 18, color: _color),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            item.message,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
          ),
        ),
      ],
    );
  }
}
