import 'package:flutter/material.dart';

import '../data/sample_kitchen_orders.dart';
import '../models/kitchen_order.dart';
import '../models/order_status.dart';

class KitchenDashboardScreen extends StatefulWidget {
  const KitchenDashboardScreen({
    super.key,
    this.initialOrders,
  });

  final List<KitchenOrder>? initialOrders;

  @override
  State<KitchenDashboardScreen> createState() => _KitchenDashboardScreenState();
}

class _KitchenDashboardScreenState extends State<KitchenDashboardScreen> {
  late List<KitchenOrder> _orders;

  @override
  void initState() {
    super.initState();
    _orders = List.of(widget.initialOrders ?? SampleKitchenOrders.initial());
  }

  List<KitchenOrder> get _sortedOrders {
    final sorted = List<KitchenOrder>.from(_orders);
    sorted.sort((a, b) {
      final statusCompare =
          a.status.sortPriority.compareTo(b.status.sortPriority);
      if (statusCompare != 0) return statusCompare;
      return b.createdAt.compareTo(a.createdAt);
    });
    return sorted;
  }

  void _updateStatus(String orderId, OrderStatus status) {
    setState(() {
      _orders = _orders
          .map(
            (order) =>
                order.id == orderId ? order.copyWith(status: status) : order,
          )
          .toList();
    });
  }

  String _formatTime(DateTime time) {
    final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final orders = _sortedOrders;

    return Scaffold(
      backgroundColor: const Color(0xFF1E1E1E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF2D2D2D),
        foregroundColor: Colors.white,
        title: const Text(
          'Kitchen Dashboard',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
      ),
      body: orders.isEmpty
          ? const Center(
              child: Text(
                'No incoming orders',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 22,
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: orders.length,
              itemBuilder: (context, index) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _KitchenOrderCard(
                    order: orders[index],
                    formattedTime: _formatTime(orders[index].createdAt),
                    onStatusChanged: _updateStatus,
                  ),
                );
              },
            ),
    );
  }
}

class _KitchenOrderCard extends StatelessWidget {
  const _KitchenOrderCard({
    required this.order,
    required this.formattedTime,
    required this.onStatusChanged,
  });

  final KitchenOrder order;
  final String formattedTime;
  final void Function(String orderId, OrderStatus status) onStatusChanged;

  @override
  Widget build(BuildContext context) {
    final statusColor = order.status.color;

    return Card(
      color: const Color(0xFF2A2A2A),
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: statusColor, width: 4),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    'Table ${order.tableNumber}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: statusColor),
                  ),
                  child: Text(
                    order.status.label,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              formattedTime,
              style: const TextStyle(
                color: Colors.white60,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 16),
            ...order.items.map(
              (line) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${line.quantity}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        line.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (order.notes != null && order.notes!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.amber),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.note_alt, color: Colors.amber, size: 24),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        order.notes!,
                        style: const TextStyle(
                          color: Colors.amber,
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            _StatusButtons(
              currentStatus: order.status,
              onStatusSelected: (status) => onStatusChanged(order.id, status),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusButtons extends StatelessWidget {
  const _StatusButtons({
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
