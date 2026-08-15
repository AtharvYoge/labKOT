import 'package:flutter/material.dart';

import '../../../models/order_model.dart';
import '../../../services/configuration/configuration_service.dart';

/// Subtotal / GST / Grand Total block with strong total hierarchy.
class BillTotalsSection extends StatelessWidget {
  const BillTotalsSection({
    super.key,
    required this.order,
    this.gstRate,
  });

  final OrderModel order;
  final double? gstRate;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final rate = gstRate ?? ConfigurationService.instance.taxRate;

    return Column(
      children: [
        Divider(color: colorScheme.outlineVariant),
        const SizedBox(height: 8),
        _row(
          context,
          'Subtotal',
          order.formattedTotal,
        ),
        const SizedBox(height: 6),
        _row(
          context,
          'GST (${(rate * 100).toStringAsFixed(0)}%)',
          order.formattedGst(rate: rate),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: colorScheme.primaryContainer.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Text(
                'Grand Total',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const Spacer(),
              Text(
                order.formattedFinalTotal(rate: rate),
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colorScheme.onPrimaryContainer,
                    ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _row(BuildContext context, String label, String value) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
        Text(
          value,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      ],
    );
  }
}
