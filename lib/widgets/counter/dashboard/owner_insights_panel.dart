import 'package:flutter/material.dart';

import '../../../models/insights/insight.dart';
import 'dashboard_panel.dart';

/// Rule-based AI insights panel (`dashboard.insights`).
class OwnerInsightsPanel extends StatelessWidget {
  const OwnerInsightsPanel({
    super.key,
    required this.snapshot,
    this.title = 'AI Insights',
  });

  final AiInsightsSnapshot snapshot;
  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (snapshot.isEmpty) {
      return DashboardPanel(
        title: title,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            'No insights yet for ${snapshot.windowLabel}.',
            style: theme.textTheme.bodyMedium,
          ),
        ),
      );
    }

    return DashboardPanel(
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            snapshot.windowLabel,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < snapshot.insights.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _InsightTile(insight: snapshot.insights[i]),
          ],
        ],
      ),
    );
  }
}

class _InsightTile extends StatelessWidget {
  const _InsightTile({required this.insight});

  final Insight insight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _severityColor(theme, insight.severity);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: color, width: 3),
        ),
        color: color.withValues(alpha: 0.06),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  insight.title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (insight.metricValue != null)
                Text(
                  insight.metricValue!,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          if (insight.metricLabel != null) ...[
            const SizedBox(height: 2),
            Text(
              insight.metricLabel!,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 4),
          Text(insight.body, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }

  Color _severityColor(ThemeData theme, InsightSeverity severity) {
    switch (severity) {
      case InsightSeverity.positive:
        return Colors.teal.shade700;
      case InsightSeverity.warning:
        return Colors.orange.shade800;
      case InsightSeverity.critical:
        return theme.colorScheme.error;
      case InsightSeverity.info:
        return theme.colorScheme.primary;
    }
  }
}
