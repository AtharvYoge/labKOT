import 'package:flutter/foundation.dart';

import '../models/order_item.dart';
import '../models/order_model.dart';
import '../models/order_status.dart';

/// In-memory order store for the whole POS app (waiter + kitchen + billing).
///
/// Extends [ChangeNotifier] so any screen wrapped in [OrderProvider] rebuilds
/// automatically when orders change. Later you can swap this for Firebase sync.
class OrderService extends ChangeNotifier {
  /// Private list — use [orders] or [sortedOrders] to read from outside.
  final List<OrderModel> _orders = [];

  /// All active orders (cannot be modified from outside).
  List<OrderModel> get orders => List.unmodifiable(_orders);

  /// Same orders as [orders], but newest [OrderModel.timestamp] first.
  List<OrderModel> get sortedOrders {
    final sorted = List<OrderModel>.from(_orders);
    sorted.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return sorted;
  }

  /// How many orders are currently in memory.
  int get orderCount => _orders.length;

  /// Creates a new order from the waiter menu and adds it to the top of the list.
  ///
  /// Does nothing if [items] is empty. Calls [notifyListeners] so the kitchen
  /// dashboard updates immediately.
  void addOrder({
    required int tableNumber,
    required List<OrderItem> items,
    String? notes,
  }) {
    if (items.isEmpty) return;

    final order = OrderModel(
      orderId: DateTime.now().millisecondsSinceEpoch.toString(),
      tableNumber: tableNumber,
      items: items,
      notes: (notes == null || notes.trim().isEmpty) ? null : notes.trim(),
      timestamp: DateTime.now(),
      orderStatus: OrderStatus.newOrder,
    );

    _orders.insert(0, order);
    notifyListeners();
  }

  /// Changes the kitchen status of one order (New → Preparing → Ready).
  ///
  /// For [OrderStatus.served], use [markOrderServed] so the order is removed
  /// automatically after completion. Calls [notifyListeners] on each change.
  void updateStatus(String orderId, OrderStatus status) {
    final index = _orders.indexWhere((order) => order.orderId == orderId);
    if (index == -1) return;

    _orders[index] = _orders[index].withStatus(status);
    notifyListeners();
  }

  /// Marks an order as served, then removes it after [_servedDisplayDuration].
  ///
  /// The kitchen dashboard shows "Served" briefly, then the card disappears.
  static const Duration servedDisplayDuration = Duration(seconds: 2);

  void markOrderServed(String orderId) {
    final index = _orders.indexWhere((order) => order.orderId == orderId);
    if (index == -1) return;

    _orders[index] = _orders[index].withStatus(OrderStatus.served);
    notifyListeners();

    Future.delayed(servedDisplayDuration, () {
      final order = findOrderById(orderId);
      if (order != null && order.orderStatus == OrderStatus.served) {
        removeOrder(orderId);
      }
    });
  }

  /// Orders visible on the kitchen screen (includes served during brief removal delay).
  List<OrderModel> get kitchenOrders => sortedOrders;

  /// Removes a single order by id (e.g. mistaken order or manual cleanup).
  void removeOrder(String orderId) {
    final countBefore = _orders.length;
    _orders.removeWhere((order) => order.orderId == orderId);
    if (_orders.length < countBefore) notifyListeners();
  }

  /// Removes every order marked [OrderStatus.served] from memory.
  ///
  /// Use this to clear completed orders from the kitchen dashboard.
  /// Returns how many orders were removed.
  int removeCompletedOrders() {
    final before = _orders.length;
    _orders.removeWhere((order) => order.orderStatus == OrderStatus.served);
    final removed = before - _orders.length;
    if (removed > 0) notifyListeners();
    return removed;
  }

  /// Looks up one order by id. Returns `null` if it does not exist.
  OrderModel? findOrderById(String orderId) {
    for (final order in _orders) {
      if (order.orderId == orderId) return order;
    }
    return null;
  }
}
