import 'package:flutter/material.dart';

import '../../models/counter/counter_nav_destination.dart';
import 'counter_nav_item.dart';

/// Left navigation for LabKOT Counter (extended or compact rail).
class CounterSidebar extends StatelessWidget {
  const CounterSidebar({
    super.key,
    required this.selected,
    required this.onDestinationSelected,
    this.extended = true,
    this.billingBadgeCount = 0,
  });

  final CounterNavDestination selected;
  final ValueChanged<CounterNavDestination> onDestinationSelected;
  final bool extended;
  final int billingBadgeCount;

  static const double extendedWidth = 240;
  static const double compactWidth = 72;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final width = extended ? extendedWidth : compactWidth;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
      width: width,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        border: Border(
          right: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                extended ? 16 : 8,
                20,
                extended ? 16 : 8,
                12,
              ),
              child: extended
                  ? Row(
                      children: [
                        Icon(
                          Icons.storefront,
                          color: colorScheme.primary,
                          size: 28,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'LabKOT',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: colorScheme.primary,
                                    ),
                              ),
                              Text(
                                'Counter',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelMedium
                                    ?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Tooltip(
                      message: 'LabKOT Counter',
                      child: Icon(
                        Icons.storefront,
                        color: colorScheme.primary,
                        size: 28,
                      ),
                    ),
            ),
            const SizedBox(height: 8),
            for (final destination in CounterNavDestination.values)
              CounterNavItem(
                destination: destination,
                selected: destination == selected,
                compact: !extended,
                badgeCount: destination == CounterNavDestination.billing
                    ? billingBadgeCount
                    : null,
                onTap: () => onDestinationSelected(destination),
              ),
            const Spacer(),
            if (extended)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Master terminal',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
