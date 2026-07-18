import 'package:flutter/material.dart';

import '../../models/counter/counter_nav_destination.dart';

/// Single row in the Counter sidebar / drawer.
class CounterNavItem extends StatelessWidget {
  const CounterNavItem({
    super.key,
    required this.destination,
    required this.selected,
    required this.onTap,
    this.compact = false,
    this.badgeCount,
  });

  final CounterNavDestination destination;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;
  final int? badgeCount;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final foreground = selected
        ? colorScheme.onSecondaryContainer
        : colorScheme.onSurfaceVariant;
    final background = selected
        ? colorScheme.secondaryContainer
        : Colors.transparent;

    final icon = Icon(
      selected ? destination.selectedIcon : destination.icon,
      color: foreground,
    );

    final label = Text(
      destination.label,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: foreground,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
    );

    Widget leading = icon;
    if (badgeCount != null && badgeCount! > 0) {
      leading = Badge(
        label: Text('$badgeCount'),
        child: icon,
      );
    }

    if (compact) {
      return Tooltip(
        message: destination.label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: leading,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                leading,
                const SizedBox(width: 12),
                Expanded(child: label),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
