import '../../models/order_item.dart';
import '../../models/order_model.dart';
import '../../models/order_status.dart';
import '../../models/restaurant_table.dart';
import '../../models/table_status.dart';
import '../database/database_service.dart';
import '../database/order_repository.dart';
import '../database/table_repository.dart';
import '../../utils/table_status_mapper.dart';
import 'order_backend.dart';
import 'restaurant_state_snapshot.dart';

/// SQLite owner — used only on the billing master terminal.
class LocalDatabaseBackend implements OrderBackend {
  final OrderRepository _orderRepository = OrderRepository();
  final TableRepository _tableRepository = TableRepository();

  @override
  Future<void> initialize({bool resetOnStart = false}) async {
    if (resetOnStart) {
      await DatabaseService.instance.clearAllData();
    }
    await _tableRepository.ensureDefaultTables();
  }

  @override
  Future<RestaurantStateSnapshot> fetchState() async {
    final orders = await _orderRepository.fetchOrders();
    final tables = await _tableRepository.fetchTables();
    return RestaurantStateSnapshot(orders: orders, tables: tables);
  }

  @override
  Future<void> addOrder({
    required int tableNumber,
    required List<OrderItem> items,
    String? notes,
  }) async {
    if (items.isEmpty) return;

    final order = OrderModel(
      orderId: DateTime.now().millisecondsSinceEpoch.toString(),
      tableNumber: tableNumber,
      items: items,
      notes: (notes == null || notes.trim().isEmpty) ? null : notes.trim(),
      timestamp: DateTime.now(),
      orderStatus: OrderStatus.newOrder,
    );

    await _orderRepository.insertOrder(order);
    await _syncTableStatesFromOrders();
  }

  @override
  Future<void> updateKitchenStatus(String orderId, OrderStatus status) async {
    if (!OrderStatusX.kitchenStatuses.contains(status)) return;

    final orders = await _orderRepository.fetchOrders();
    OrderModel? order;
    for (final candidate in orders) {
      if (candidate.orderId == orderId) {
        order = candidate;
        break;
      }
    }

    final readyAt = status == OrderStatus.ready && order?.readyAt == null
        ? DateTime.now()
        : order?.readyAt;

    await _orderRepository.updateOrderStatus(orderId, status, readyAt: readyAt);
    await _syncTableStatesFromOrders();
  }

  @override
  Future<void> markFoodDelivered(int tableNumber) async {
    final tables = await _tableRepository.fetchTables();
    final table = tables.firstWhere(
      (t) => t.number == tableNumber,
      orElse: () => const RestaurantTable(
        id: 0,
        number: 0,
        seats: 0,
        status: TableStatus.available,
      ),
    );
    if (table.number == 0 || table.status != TableStatus.ready) return;

    final orders = await _orderRepository.fetchOrders();
    for (final order in orders) {
      if (order.tableNumber == tableNumber && order.diningStartedAt == null) {
        await _orderRepository.updateDiningStartedAt(order.orderId, DateTime.now());
        break;
      }
    }
    await _tableRepository.updateTableStatus(tableNumber, TableStatus.dining);
  }

  @override
  Future<void> markBillRequested(int tableNumber) async {
    final tables = await _tableRepository.fetchTables();
    final table = tables.firstWhere(
      (t) => t.number == tableNumber,
      orElse: () => const RestaurantTable(
        id: 0,
        number: 0,
        seats: 0,
        status: TableStatus.available,
      ),
    );
    if (table.number == 0 || table.status != TableStatus.dining) return;

    final orders = await _orderRepository.fetchOrders();
    for (final order in orders) {
      if (order.tableNumber == tableNumber) {
        await _orderRepository.createBillingRequest(
          orderId: order.orderId,
          tableNumber: tableNumber,
          requestedAt: DateTime.now(),
        );
        break;
      }
    }
    await _tableRepository.updateTableStatus(tableNumber, TableStatus.billing);
  }

  @override
  Future<void> completePayment(
    int tableNumber, {
    String paymentMethod = 'cash',
  }) async {
    final tables = await _tableRepository.fetchTables();
    final isBilling = tables.any(
      (t) => t.number == tableNumber && t.status == TableStatus.billing,
    );
    if (!isBilling) return;

    await _orderRepository.markBillingPaid(
      tableNumber: tableNumber,
      paidAt: DateTime.now(),
      paymentMethod: paymentMethod,
    );
    await _orderRepository.deleteOrdersForTable(tableNumber);
    await _tableRepository.updateTableStatus(tableNumber, TableStatus.available);
  }

  Future<void> _syncTableStatesFromOrders() async {
    final orders = await _orderRepository.fetchOrders();
    final tables = await _tableRepository.fetchTables();
    for (final table in tables) {
      if (table.status.isPostKitchen) continue;
      OrderModel? order;
      for (final candidate in orders) {
        if (candidate.tableNumber == table.number) {
          order = candidate;
          break;
        }
      }
      final newStatus = order == null
          ? TableStatus.available
          : TableStatusMapper.fromOrderStatus(order.orderStatus);
      if (table.status != newStatus) {
        await _tableRepository.updateTableStatus(table.number, newStatus);
      }
    }
  }

  @override
  Future<void> dispose() async {}
}
