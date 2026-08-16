import 'package:flutter/material.dart';

import '../../models/counter/counter_nav_destination.dart';
import '../../services/auth/auth_session_service.dart';
import '../../services/configuration/configuration_service.dart';
import 'counter_nav_item.dart';

/// Left navigation for LabKOT Counter (extended or compact rail).
///
/// Sales / Reports visibility is gated by [FeatureConfiguration].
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
    final config = ConfigurationService.instance;

    return ListenableBuilder(
      listenable: Listenable.merge([config, AuthSessionService.instance]),
      builder: (context, _) {
        final restaurantName = config.restaurant.displayName;
        final counterLabel = config.entities.label('counter');
        final destinations = CounterNavDestinationX.visibleFor(
          config.features,
          allowsPermission: AuthSessionService.instance.allows,
        );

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
                                    restaurantName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          color: colorScheme.primary,
                                        ),
                                  ),
                                  Text(
                                    counterLabel,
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
                          message: '$restaurantName $counterLabel',
                          child: Icon(
                            Icons.storefront,
                            color: colorScheme.primary,
                            size: 28,
                          ),
                        ),
                ),
                const SizedBox(height: 8),
                for (final destination in destinations)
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
      },
    );
  }
}
