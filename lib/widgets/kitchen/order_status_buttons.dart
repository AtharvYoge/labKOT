import 'package:flutter/material.dart';

import '../../models/order_status.dart';

/// New / Preparing / Ready buttons for kitchen (and future expo) screens.
class OrderStatusButtons extends StatelessWidget {
  const OrderStatusButtons({
    super.key,
    required this.currentStatus,
    required this.onStatusSelected,
  });

  final OrderStatus currentStatus;
  final ValueChanged<OrderStatus> onStatusSelected;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: OrderStatus.values.map((status) {
        final isSelected = status == currentStatus;
        final color = status.color;

        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(
              right: status != OrderStatus.values.last ? 8 : 0,
            ),
            child: FilledButton(
              onPressed: () => onStatusSelected(status),
              style: FilledButton.styleFrom(
                backgroundColor:
                    isSelected ? color : color.withValues(alpha: 0.2),
                foregroundColor: isSelected ? Colors.white : color,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(color: color, width: 2),
                ),
              ),
              child: Text(
                status.label,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
