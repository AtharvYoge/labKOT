import 'package:flutter/material.dart';

import '../../utils/elapsed_time_formatter.dart';

/// Shows how long an order has been waiting (updates when parent rebuilds each second).
class ElapsedWaitBadge extends StatelessWidget {
  const ElapsedWaitBadge({
    super.key,
    required this.orderTime,
    required this.now,
  });

  final DateTime orderTime;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final elapsed = now.difference(orderTime);
    final isLongWait = ElapsedTimeFormatter.isLongWait(elapsed);
    final color = isLongWait ? Colors.redAccent : Colors.cyanAccent;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.timer, color: color, size: 20),
          const SizedBox(width: 6),
          Text(
            ElapsedTimeFormatter.waitingLabel(elapsed),
            style: TextStyle(
              color: color,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
