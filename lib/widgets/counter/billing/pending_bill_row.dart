import 'package:flutter/material.dart';

import '../../../models/order_model.dart';
import '../../../models/restaurant_table.dart';
import '../../../services/configuration/configuration_service.dart';
import '../../../utils/date_time_formatter.dart';
import '../../../utils/elapsed_time_formatter.dart';

/// Compact clickable row in the pending billing queue.
class PendingBillRow extends StatelessWidget {
  const PendingBillRow({
    super.key,
    required this.table,
    required this.order,
    required this.selected,
    required this.onTap,
    this.gstRate,
    this.now,
  });

  final RestaurantTable table;
  final OrderModel order;
  final bool selected;
  final VoidCallback onTap;
  final double? gstRate;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final clock = now ?? DateTime.now();
    final requestedAt = order.billRequestedAt;
    final elapsedLabel = requestedAt == null
        ? null
        : 'Requested ${ElapsedTimeFormatter.format(clock.difference(requestedAt))} ago';

    return Material(
      color: selected
          ? colorScheme.secondaryContainer.withValues(alpha: 0.85)
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                width: 3,
                color: selected ? colorScheme.primary : Colors.transparent,
              ),
              bottom: BorderSide(color: colorScheme.outlineVariant),
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: selected
                    ? colorScheme.primary
                    : colorScheme.surfaceContainerHighest,
                foregroundColor: selected
                    ? colorScheme.onPrimary
                    : colorScheme.onSurfaceVariant,
                child: Text(
                  '${table.number}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${ConfigurationService.instance.entities.label('table')} ${table.number}',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        '${order.totalQuantity} item${order.totalQuantity == 1 ? '' : 's'}',
                        ?elapsedLabel,
                        if (requestedAt != null)
                          DateTimeFormatter.to12HourTime(requestedAt),
                      ].join(' · '),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                order.formattedFinalTotal(
                  rate: gstRate ?? ConfigurationService.instance.taxRate,
                ),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
