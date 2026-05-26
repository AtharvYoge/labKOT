import 'kitchen_order_line.dart';
import 'order_status.dart';

class KitchenOrder {
  const KitchenOrder({
    required this.id,
    required this.tableNumber,
    required this.items,
    required this.createdAt,
    this.notes,
    this.status = OrderStatus.newOrder,
  });

  final String id;
  final int tableNumber;
  final List<KitchenOrderLine> items;
  final String? notes;
  final DateTime createdAt;
  final OrderStatus status;

  KitchenOrder copyWith({
    OrderStatus? status,
  }) {
    return KitchenOrder(
      id: id,
      tableNumber: tableNumber,
      items: items,
      notes: notes,
      createdAt: createdAt,
      status: status ?? this.status,
    );
  }
}
