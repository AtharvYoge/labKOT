import '../models/order_status.dart';
import 'order_service.dart';

/// Kitchen dashboard actions only (New, Preparing, Ready).
class KitchenWorkflow {
  static Future<void> handleStatusChange(
    OrderService orderService,
    String orderId,
    OrderStatus status,
  ) {
    return orderService.updateKitchenStatus(orderId, status);
  }
}
