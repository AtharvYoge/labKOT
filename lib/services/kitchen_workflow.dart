import '../models/order_item.dart';
import '../models/order_status.dart';
import 'order_service.dart';

/// Kitchen dashboard actions (status + void/cancel ticket hooks).
class KitchenWorkflow {
  static Future<void> handleStatusChange(
    OrderService orderService,
    String orderId,
    OrderStatus status,
  ) {
    return orderService.updateKitchenStatus(orderId, status);
  }

  static Future<void> voidOrder(
    OrderService orderService, {
    required String orderId,
    List<OrderItem>? items,
    String? reason,
  }) {
    return orderService.voidOrder(
      orderId: orderId,
      items: items,
      reason: reason,
    );
  }

  static Future<void> cancelOrder(
    OrderService orderService, {
    required String orderId,
    String? reason,
  }) {
    return orderService.cancelOrder(orderId: orderId, reason: reason);
  }
}
