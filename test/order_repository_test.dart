import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/order_item.dart';
import 'package:restaurant_pos/models/order_model.dart';
import 'package:restaurant_pos/models/order_status.dart';
import 'package:restaurant_pos/services/database/database_service.dart';
import 'package:restaurant_pos/services/database/order_repository.dart';
import 'package:restaurant_pos/services/order_service.dart';

import 'support/test_database.dart';

void main() {
  setUpAll(configureTestDatabase);

  setUp(() async {
    await resetTestDatabase();
    final boot = OrderService.local(enablePolling: false, resetOnStart: true);
    await boot.initialized;
    boot.dispose();
  });

  test('insertOrder writes header and items together', () async {
    final repo = OrderRepository();
    await repo.insertOrder(
      OrderModel(
        orderId: 'ord-ok',
        tableNumber: 1,
        items: const [
          OrderItem(name: 'Tea', quantity: 2, unitPrice: 20),
          OrderItem(name: 'Samosa', quantity: 1, unitPrice: 30),
        ],
        timestamp: DateTime(2026, 8, 15),
        orderStatus: OrderStatus.newOrder,
      ),
    );

    final orders = await repo.fetchOrders();
    expect(orders, hasLength(1));
    expect(orders.first.items, hasLength(2));
    expect(orders.first.totalAmount, 70);
  });

  test('insertOrder rolls back header when item insert fails', () async {
    final db = await DatabaseService.instance.database;
    await db.execute('''
CREATE TRIGGER fail_order_items BEFORE INSERT ON order_items
BEGIN
  SELECT RAISE(ABORT, 'forced item failure');
END;
''');

    final repo = OrderRepository();
    await expectLater(
      repo.insertOrder(
        OrderModel(
          orderId: 'ord-partial',
          tableNumber: 2,
          items: const [
            OrderItem(name: 'Tea', quantity: 1, unitPrice: 20),
          ],
          timestamp: DateTime(2026, 8, 15),
          orderStatus: OrderStatus.newOrder,
        ),
      ),
      throwsA(anything),
    );

    final headers = await db.query('orders', where: 'order_id = ?', whereArgs: [
      'ord-partial',
    ]);
    final items = await db.query(
      'order_items',
      where: 'order_id = ?',
      whereArgs: ['ord-partial'],
    );
    expect(headers, isEmpty);
    expect(items, isEmpty);
  });
}
