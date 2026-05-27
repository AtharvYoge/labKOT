import '../models/order_status.dart';
import 'order_service.dart';

/// Kitchen-specific actions — keeps UI screens thin and easy to read.
class KitchenWorkflow {
  /// Handles a status button tap on the kitchen dashboard.
  ///
  /// Normal statuses update immediately. [OrderStatus.served] marks the order
  /// served and [OrderService] removes it automatically after a short delay.
  static void handleStatusChange(
    OrderService orderService,
    String orderId,
    OrderStatus status,
  ) {
    if (status == OrderStatus.served) {
      orderService.markOrderServed(orderId);
    } else {
      orderService.updateStatus(orderId, status);
    }
  }
}
