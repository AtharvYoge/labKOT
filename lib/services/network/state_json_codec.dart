import '../../models/order_item.dart';
import '../../models/order_model.dart';
import '../../models/order_status.dart';
import '../../models/restaurant_table.dart';
import '../../models/table_status.dart';
import '../../models/waiter_notification.dart';
import 'restaurant_state_snapshot.dart';

/// JSON encoding for LAN sync (no code generation — beginner-friendly).
class StateJsonCodec {
  static Map<String, dynamic> encodeSnapshot(RestaurantStateSnapshot snapshot) {
    return {
      'orders': snapshot.orders.map(encodeOrder).toList(),
      'tables': snapshot.tables.map(encodeTable).toList(),
      'notifications': snapshot.pendingNotifications
          .map(encodeNotification)
          .toList(),
    };
  }

  static RestaurantStateSnapshot decodeSnapshot(Map<String, dynamic> json) {
    final orders = (json['orders'] as List<dynamic>? ?? [])
        .map((e) => decodeOrder(e as Map<String, dynamic>))
        .toList();
    final tables = (json['tables'] as List<dynamic>? ?? [])
        .map((e) => decodeTable(e as Map<String, dynamic>))
        .toList();
    final notifications = (json['notifications'] as List<dynamic>? ?? [])
        .map((e) => decodeNotification(e as Map<String, dynamic>))
        .toList();
    return RestaurantStateSnapshot(
      orders: orders,
      tables: tables,
      pendingNotifications: notifications,
    );
  }

  static Map<String, dynamic> encodeOrder(OrderModel order) {
    return {
      'orderId': order.orderId,
      'tableNumber': order.tableNumber,
      'items': order.items.map(encodeOrderItem).toList(),
      'notes': order.notes,
      'timestamp': order.timestamp.millisecondsSinceEpoch,
      'readyAt': order.readyAt?.millisecondsSinceEpoch,
      'diningStartedAt': order.diningStartedAt?.millisecondsSinceEpoch,
      'billRequestedAt': order.billRequestedAt?.millisecondsSinceEpoch,
      'orderStatus': order.orderStatus.name,
    };
  }

  static OrderModel decodeOrder(Map<String, dynamic> json) {
    return OrderModel(
      orderId: json['orderId'] as String,
      tableNumber: json['tableNumber'] as int,
      items: (json['items'] as List<dynamic>)
          .map((e) => decodeOrderItem(e as Map<String, dynamic>))
          .toList(),
      notes: json['notes'] as String?,
      timestamp: DateTime.fromMillisecondsSinceEpoch(json['timestamp'] as int),
      readyAt: _optionalMillis(json['readyAt']),
      diningStartedAt: _optionalMillis(json['diningStartedAt']),
      billRequestedAt: _optionalMillis(json['billRequestedAt']),
      orderStatus: OrderStatus.values.byName(json['orderStatus'] as String),
    );
  }

  static Map<String, dynamic> encodeOrderItem(OrderItem item) {
    return {
      'menuItemId': item.menuItemId,
      'categoryId': item.categoryId,
      'courseId': item.courseId,
      'name': item.name,
      'quantity': item.quantity,
      'unitPrice': item.unitPrice,
    };
  }

  static OrderItem decodeOrderItem(Map<String, dynamic> json) {
    return OrderItem(
      menuItemId: json['menuItemId'] as String?,
      categoryId: json['categoryId'] as String?,
      courseId: json['courseId'] as String?,
      name: json['name'] as String,
      quantity: json['quantity'] as int,
      unitPrice: (json['unitPrice'] as num).toDouble(),
    );
  }

  static Map<String, dynamic> encodeTable(RestaurantTable table) {
    return {
      'id': table.id,
      'number': table.number,
      'seats': table.seats,
      'status': table.status.name,
    };
  }

  static RestaurantTable decodeTable(Map<String, dynamic> json) {
    return RestaurantTable(
      id: json['id'] as int,
      number: json['number'] as int,
      seats: json['seats'] as int,
      status: TableStatus.values.byName(json['status'] as String),
    );
  }

  static Map<String, dynamic> encodeNotification(WaiterNotification n) {
    return {
      'id': n.id,
      'message': n.message,
      'createdAt': n.createdAt.millisecondsSinceEpoch,
      'orderId': n.orderId,
      'tableNumber': n.tableNumber,
    };
  }

  static WaiterNotification decodeNotification(Map<String, dynamic> json) {
    return WaiterNotification(
      id: json['id'] as String,
      message: json['message'] as String,
      createdAt: DateTime.fromMillisecondsSinceEpoch(json['createdAt'] as int),
      orderId: json['orderId'] as String?,
      tableNumber: json['tableNumber'] as int?,
    );
  }

  static DateTime? _optionalMillis(Object? value) {
    if (value == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(value as int);
  }
}
