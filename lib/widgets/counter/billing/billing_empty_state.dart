import 'package:flutter/material.dart';

/// Empty states for the Counter billing workspace.
class BillingEmptyState extends StatelessWidget {
  const BillingEmptyState({
    super.key,
    required this.title,
    this.subtitle,
    this.icon = Icons.receipt_long_outlined,
  });

  /// Queue empty — no pending bills.
  const BillingEmptyState.noBills({super.key})
      : title = 'No bills waiting',
        subtitle = 'New requests appear here when a waiter asks for the bill.',
        icon = Icons.receipt_long_outlined;

  /// Detail pane with nothing selected.
  const BillingEmptyState.noSelection({super.key})
      : title = 'Select a bill',
        subtitle = 'Choose a table from the queue to review and collect payment.',
        icon = Icons.touch_app_outlined;

  final String title;
  final String? subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 48,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.45),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
              textAlign: TextAlign.center,
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 8),
              Text(
                subtitle!,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
