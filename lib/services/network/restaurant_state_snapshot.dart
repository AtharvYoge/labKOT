import '../../models/order_model.dart';
import '../../models/restaurant_table.dart';
import '../../models/waiter_notification.dart';

/// Full operational snapshot shared across waiter, kitchen, and billing.
class RestaurantStateSnapshot {
  const RestaurantStateSnapshot({
    required this.orders,
    required this.tables,
    this.pendingNotifications = const [],
  });

  final List<OrderModel> orders;
  final List<RestaurantTable> tables;
  final List<WaiterNotification> pendingNotifications;
}
