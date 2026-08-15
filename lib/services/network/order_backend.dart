import '../../models/order_item.dart';
import '../../models/order_status.dart';
import 'restaurant_state_snapshot.dart';

/// Data access for [OrderService] — local SQLite (master) or HTTP (client).
abstract class OrderBackend {
  Future<void> initialize({bool resetOnStart = false});

  Future<RestaurantStateSnapshot> fetchState();

  Future<void> addOrder({
    required int tableNumber,
    required List<OrderItem> items,
    String? notes,
  });

  Future<void> updateKitchenStatus(String orderId, OrderStatus status);

  Future<void> markFoodDelivered(int tableNumber);

  Future<void> markBillRequested(int tableNumber);

  Future<void> completePayment(
    int tableNumber, {
    String paymentMethod = 'cash',
  });

  /// Full cancel — remove order from operational store.
  Future<void> cancelOrder(String orderId);

  /// Void full order or [items] subset; removes lines / order as needed.
  Future<void> voidOrder({
    required String orderId,
    List<OrderItem>? items,
  });

  Future<void> dispose();
}
