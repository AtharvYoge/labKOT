import 'package:flutter/material.dart';

import '../../../models/order_model.dart';
import '../../../models/restaurant_table.dart';
import 'billing_empty_state.dart';
import 'pending_bill_row.dart';

/// Scrollable pending-bill queue for the Counter left pane.
class PendingBillList extends StatelessWidget {
  const PendingBillList({
    super.key,
    required this.entries,
    required this.selectedTableNumber,
    required this.onSelect,
    this.gstRate = 0.05,
    this.now,
  });

  final List<({RestaurantTable table, OrderModel order})> entries;
  final int? selectedTableNumber;
  final ValueChanged<int> onSelect;
  final double gstRate;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Row(
            children: [
              Text(
                'PENDING BILLS',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      letterSpacing: 0.6,
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurfaceVariant,
                    ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${entries.length}',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: entries.isEmpty
              ? const BillingEmptyState.noBills()
              : ListView.builder(
                  itemCount: entries.length,
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    return PendingBillRow(
                      table: entry.table,
                      order: entry.order,
                      selected: entry.table.number == selectedTableNumber,
                      gstRate: gstRate,
                      now: now,
                      onTap: () => onSelect(entry.table.number),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
