import 'package:sqflite/sqflite.dart';

import '../../models/order_item.dart';
import '../../models/order_model.dart';
import '../../models/order_status.dart';
import 'database_service.dart';

/// Handles order, item, and billing request persistence in SQLite.
class OrderRepository {
  Future<DatabaseExecutor> _executor([DatabaseExecutor? executor]) async {
    return executor ?? await DatabaseService.instance.database;
  }

  Future<List<OrderModel>> fetchOrders({DatabaseExecutor? executor}) async {
    final db = await _executor(executor);
    final orderRows = await db.query('orders', orderBy: 'created_at DESC');
    if (orderRows.isEmpty) return [];

    final itemRows = await db.query('order_items');
    final itemsByOrder = <String, List<OrderItem>>{};
    for (final row in itemRows) {
      final orderId = row['order_id'] as String;
      final item = OrderItem(
        menuItemId: row['menu_item_id'] as String?,
        categoryId: row['category_id'] as String?,
        courseId: row['course_id'] as String?,
        name: row['name'] as String,
        quantity: row['quantity'] as int,
        unitPrice: (row['unit_price'] as num).toDouble(),
      );
      itemsByOrder.putIfAbsent(orderId, () => []).add(item);
    }

    DateTime? millisToDate(Object? value) =>
        value == null ? null : DateTime.fromMillisecondsSinceEpoch(value as int);

    return orderRows.map((row) {
      final orderId = row['order_id'] as String;
      return OrderModel(
        orderId: orderId,
        tableNumber: row['table_number'] as int,
        items: itemsByOrder[orderId] ?? const [],
        timestamp: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
        readyAt: millisToDate(row['ready_at']),
        diningStartedAt: millisToDate(row['dining_started_at']),
        billRequestedAt: millisToDate(row['bill_requested_at']),
        notes: row['notes'] as String?,
        orderStatus: OrderStatus.values.byName(row['order_status'] as String),
      );
    }).toList();
  }

  /// Orders for one table (payment path — pass [executor] inside a transaction).
  Future<List<OrderModel>> fetchOrdersForTable(
    int tableNumber, {
    DatabaseExecutor? executor,
  }) async {
    final all = await fetchOrders(executor: executor);
    return all.where((o) => o.tableNumber == tableNumber).toList();
  }

  Future<void> insertOrder(
    OrderModel order, {
    DatabaseExecutor? executor,
  }) async {
    if (executor != null) {
      await _insertOrderBody(executor, order);
      return;
    }
    final db = await DatabaseService.instance.database;
    await db.transaction((txn) => _insertOrderBody(txn, order));
  }

  Future<void> _insertOrderBody(
    DatabaseExecutor db,
    OrderModel order,
  ) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.insert('orders', {
      'order_id': order.orderId,
      'table_number': order.tableNumber,
      'notes': order.notes,
      'order_status': order.orderStatus.name,
      'created_at': order.timestamp.millisecondsSinceEpoch,
      'ready_at': order.readyAt?.millisecondsSinceEpoch,
      'dining_started_at': order.diningStartedAt?.millisecondsSinceEpoch,
      'bill_requested_at': order.billRequestedAt?.millisecondsSinceEpoch,
      'updated_at': now,
    });

    final batch = db.batch();
    for (final item in order.items) {
      batch.insert('order_items', {
        'order_id': order.orderId,
        'menu_item_id': item.menuItemId,
        'category_id': item.categoryId,
        'course_id': item.courseId,
        'name': item.name,
        'quantity': item.quantity,
        'unit_price': item.unitPrice,
      });
    }
    await batch.commit(noResult: true);
  }

  Future<void> updateOrderStatus(
    String orderId,
    OrderStatus status, {
    DateTime? readyAt,
  }) async {
    final db = await DatabaseService.instance.database;
    await db.update(
      'orders',
      {
        'order_status': status.name,
        'ready_at': readyAt?.millisecondsSinceEpoch,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'order_id = ?',
      whereArgs: [orderId],
    );
  }

  Future<void> updateDiningStartedAt(String orderId, DateTime when) async {
    final db = await DatabaseService.instance.database;
    await db.update(
      'orders',
      {
        'dining_started_at': when.millisecondsSinceEpoch,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'order_id = ?',
      whereArgs: [orderId],
    );
  }

  Future<void> createBillingRequest({
    required String orderId,
    required int tableNumber,
    required DateTime requestedAt,
  }) async {
    final db = await DatabaseService.instance.database;
    await db.update(
      'orders',
      {
        'bill_requested_at': requestedAt.millisecondsSinceEpoch,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'order_id = ?',
      whereArgs: [orderId],
    );

    await db.insert('billing_requests', {
      'order_id': orderId,
      'table_number': tableNumber,
      'requested_at': requestedAt.millisecondsSinceEpoch,
      'payment_method': null,
      'paid_at': null,
      'status': 'pending',
    });
  }

  Future<void> markBillingPaid({
    required int tableNumber,
    required DateTime paidAt,
    required String paymentMethod,
    DatabaseExecutor? executor,
  }) async {
    final db = await _executor(executor);
    await db.update(
      'billing_requests',
      {
        'paid_at': paidAt.millisecondsSinceEpoch,
        'payment_method': paymentMethod,
        'status': 'paid',
      },
      where: 'table_number = ? AND status = ?',
      whereArgs: [tableNumber, 'pending'],
    );
  }

  Future<void> deleteOrdersForTable(
    int tableNumber, {
    DatabaseExecutor? executor,
  }) async {
    final db = await _executor(executor);
    final rows = await db.query(
      'orders',
      columns: ['order_id'],
      where: 'table_number = ?',
      whereArgs: [tableNumber],
    );
    final orderIds = rows.map((e) => e['order_id'] as String).toList();

    if (orderIds.isNotEmpty) {
      await db.delete(
        'order_items',
        where: 'order_id IN (${List.filled(orderIds.length, '?').join(',')})',
        whereArgs: orderIds,
      );
      await db.delete(
        'orders',
        where: 'order_id IN (${List.filled(orderIds.length, '?').join(',')})',
        whereArgs: orderIds,
      );
    }
  }

  /// Deletes a single operational order and its line items.
  Future<void> deleteOrder(
    String orderId, {
    DatabaseExecutor? executor,
  }) async {
    final db = await _executor(executor);
    await db.delete(
      'order_items',
      where: 'order_id = ?',
      whereArgs: [orderId],
    );
    await db.delete(
      'orders',
      where: 'order_id = ?',
      whereArgs: [orderId],
    );
  }

  /// Replaces all line items for [orderId] (partial void remainder).
  Future<void> replaceOrderItems(
    String orderId,
    List<OrderItem> items, {
    DatabaseExecutor? executor,
  }) async {
    if (executor != null) {
      await _replaceOrderItemsBody(executor, orderId, items);
      return;
    }
    final db = await DatabaseService.instance.database;
    await db.transaction(
      (txn) => _replaceOrderItemsBody(txn, orderId, items),
    );
  }

  Future<void> _replaceOrderItemsBody(
    DatabaseExecutor db,
    String orderId,
    List<OrderItem> items,
  ) async {
    await db.delete(
      'order_items',
      where: 'order_id = ?',
      whereArgs: [orderId],
    );
    final batch = db.batch();
    for (final item in items) {
      batch.insert('order_items', {
        'order_id': orderId,
        'menu_item_id': item.menuItemId,
        'category_id': item.categoryId,
        'course_id': item.courseId,
        'name': item.name,
        'quantity': item.quantity,
        'unit_price': item.unitPrice,
      });
    }
    await batch.commit(noResult: true);
    await db.update(
      'orders',
      {'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: 'order_id = ?',
      whereArgs: [orderId],
    );
  }
}
