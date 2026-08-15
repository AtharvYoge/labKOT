import 'package:flutter/material.dart';

import '../../../models/reports/sales_report.dart';

/// Compact reporting workspace header.
class ReportsHeader extends StatelessWidget {
  const ReportsHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Reports',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 2),
        Text(
          'Closing reports & ledger exports',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}

/// Quick preset cards.
class QuickReportCards extends StatelessWidget {
  const QuickReportCards({
    super.key,
    required this.selected,
    required this.onSelect,
  });

  final QuickReportPreset selected;
  final ValueChanged<QuickReportPreset> onSelect;

  @override
  Widget build(BuildContext context) {
    final presets = QuickReportPreset.values;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final preset in presets)
          ChoiceChip(
            label: Text(preset.label),
            selected: selected == preset,
            onSelected: (_) => onSelect(preset),
          ),
      ],
    );
  }
}
