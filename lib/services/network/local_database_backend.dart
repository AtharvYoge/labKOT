import '../../models/billing/table_check.dart';
import '../../models/order_item.dart';
import '../../models/order_model.dart';
import '../../models/order_status.dart';
import '../../models/restaurant_table.dart';
import '../../models/sale.dart';
import '../../models/table_status.dart';
import '../cloud/cloud_backup_service.dart';
import '../database/database_service.dart';
import '../database/order_repository.dart';
import '../database/sale_repository.dart';
import '../database/table_repository.dart';
import '../../utils/table_status_mapper.dart';
import '../configuration/configuration_service.dart';
import 'order_backend.dart';
import 'restaurant_state_snapshot.dart';

/// SQLite owner — used only on the billing master terminal.
class LocalDatabaseBackend implements OrderBackend {
  final OrderRepository _orderRepository = OrderRepository();
  final TableRepository _tableRepository = TableRepository();
  final SaleRepository _saleRepository = SaleRepository();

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
        await _orderRepository.updateDiningStartedAt(
          order.orderId,
          DateTime.now(),
        );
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
    final db = await DatabaseService.instance.database;
    Sale? newlyCommittedSale;

    // Exclusive txn serializes LAN/UI races; status + orders re-read inside.
    await db.transaction((txn) async {
      final status = await _tableRepository.fetchTableStatus(
        tableNumber,
        executor: txn,
      );
      if (status != TableStatus.billing) {
        // Idempotent: already paid / not ready — no second ledger write.
        return;
      }

      final tableOrders = await _orderRepository.fetchOrdersForTable(
        tableNumber,
        executor: txn,
      );
      final check = TableCheck.forTable(tableOrders, tableNumber);
      final paidAt = DateTime.now();
      final sale = check.toSale(
        paidAt: paidAt,
        paymentMethod: paymentMethod,
        taxRate: ConfigurationService.instance.taxRate,
      );

      if (sale != null) {
        final inserted = await _saleRepository.insertSaleIfAbsent(
          sale,
          executor: txn,
        );
        if (inserted) {
          newlyCommittedSale = sale;
        }
        // If !inserted: unique sale_id already present — still clear ops below.
      }

      await _orderRepository.markBillingPaid(
        tableNumber: tableNumber,
        paidAt: paidAt,
        paymentMethod: paymentMethod,
        executor: txn,
      );
      await _orderRepository.deleteOrdersForTable(tableNumber, executor: txn);
      await _tableRepository.updateTableStatus(
        tableNumber,
        TableStatus.available,
        executor: txn,
      );
    }, exclusive: true);

    // Post-commit cloud enqueue — only for a newly written ledger row.
    final sale = newlyCommittedSale;
    if (sale != null) {
      await CloudBackupService.instance.enqueueSale(sale);
    }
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
  Future<void> cancelOrder(String orderId) async {
    await _orderRepository.deleteOrder(orderId);
    await _syncTableStatesFromOrders();
  }

  @override
  Future<void> voidOrder({
    required String orderId,
    List<OrderItem>? items,
  }) async {
    final orders = await _orderRepository.fetchOrders();
    OrderModel? order;
    for (final candidate in orders) {
      if (candidate.orderId == orderId) {
        order = candidate;
        break;
      }
    }
    if (order == null) return;

    if (items == null || items.isEmpty) {
      await _orderRepository.deleteOrder(orderId);
      await _syncTableStatesFromOrders();
      return;
    }

    final remaining = _subtractVoidedItems(order.items, items);
    if (remaining.isEmpty) {
      await _orderRepository.deleteOrder(orderId);
    } else {
      await _orderRepository.replaceOrderItems(orderId, remaining);
    }
    await _syncTableStatesFromOrders();
  }

  /// Removes first matching occurrence of each voided line from [current].
  List<OrderItem> _subtractVoidedItems(
    List<OrderItem> current,
    List<OrderItem> voided,
  ) {
    final remaining = List<OrderItem>.from(current);
    for (final target in voided) {
      final index = remaining.indexWhere(
        (item) =>
            item.name == target.name &&
            item.quantity == target.quantity &&
            item.unitPrice == target.unitPrice &&
            item.menuItemId == target.menuItemId &&
            item.categoryId == target.categoryId &&
            item.courseId == target.courseId,
      );
      if (index >= 0) remaining.removeAt(index);
    }
    return remaining;
  }

  @override
  Future<void> dispose() async {}
}
