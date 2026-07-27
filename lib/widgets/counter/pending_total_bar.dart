import 'package:flutter/material.dart';

import '../../utils/currency_formatter.dart';

/// Sticky footer showing pending billing total.
class PendingTotalBar extends StatelessWidget {
  const PendingTotalBar({
    super.key,
    required this.pendingCount,
    required this.totalAmount,
  });

  final int pendingCount;
  final double totalAmount;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Material(
      elevation: 2,
      color: colorScheme.surface,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: colorScheme.outlineVariant),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Icon(Icons.payments_outlined, color: colorScheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  pendingCount == 0
                      ? 'No pending bills'
                      : '$pendingCount pending bill${pendingCount == 1 ? '' : 's'}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              Text(
                'Pending Total: ${CurrencyFormatter.format(totalAmount)}',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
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
