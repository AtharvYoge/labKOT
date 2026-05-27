import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/order_item.dart';
import 'package:restaurant_pos/models/order_status.dart';
import 'package:restaurant_pos/services/order_service.dart';

void main() {
  test('addOrder stores order and notifies listeners', () {
    final service = OrderService();
    var notified = false;
    service.addListener(() => notified = true);

    service.addOrder(
      tableNumber: 2,
      items: const [
        OrderItem(name: 'Pizza', quantity: 1, unitPrice: 12.99),
      ],
      notes: 'Extra cheese',
    );

    expect(service.orders.length, 1);
    expect(service.orders.first.tableNumber, 2);
    expect(service.orders.first.orderStatus, OrderStatus.newOrder);
    expect(service.orders.first.totalAmount, 12.99);
    expect(notified, isTrue);
  });

  test('updateStatus changes order status', () {
    final service = OrderService();
    service.addOrder(
      tableNumber: 1,
      items: const [OrderItem(name: 'Tea', quantity: 2, unitPrice: 2.5)],
    );

    final orderId = service.orders.first.orderId;
    service.updateStatus(orderId, OrderStatus.preparing);

    expect(service.orders.first.orderStatus, OrderStatus.preparing);
  });

  test('sortedOrders lists newest orders first', () {
    final service = OrderService();

    service.addOrder(
      tableNumber: 1,
      items: const [OrderItem(name: 'First', quantity: 1, unitPrice: 1)],
    );
    final olderId = service.orders.first.orderId;

    service.addOrder(
      tableNumber: 2,
      items: const [OrderItem(name: 'Second', quantity: 1, unitPrice: 1)],
    );

    expect(service.sortedOrders.first.tableNumber, 2);
    expect(service.sortedOrders.last.orderId, olderId);
  });

  test('removeCompletedOrders removes only served orders', () {
    final service = OrderService();

    service.addOrder(
      tableNumber: 1,
      items: const [OrderItem(name: 'A', quantity: 1, unitPrice: 1)],
    );
    service.addOrder(
      tableNumber: 2,
      items: const [OrderItem(name: 'B', quantity: 1, unitPrice: 1)],
    );

    final servedId = service.orders.first.orderId;
    service.updateStatus(servedId, OrderStatus.served);

    final removed = service.removeCompletedOrders();

    expect(removed, 1);
    expect(service.orderCount, 1);
    expect(service.orders.first.orderStatus, OrderStatus.newOrder);
  });

  test('markOrderServed removes order after delay', () async {
    final service = OrderService();
    service.addOrder(
      tableNumber: 1,
      items: const [OrderItem(name: 'Salad', quantity: 1, unitPrice: 8)],
    );

    final orderId = service.orders.first.orderId;
    service.markOrderServed(orderId);

    expect(service.orders.first.orderStatus, OrderStatus.served);

    await Future<void>.delayed(OrderService.servedDisplayDuration);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(service.orderCount, 0);
  });

  test('removeOrder deletes one order by id', () {
    final service = OrderService();
    service.addOrder(
      tableNumber: 3,
      items: const [OrderItem(name: 'Soup', quantity: 1, unitPrice: 5)],
    );

    final id = service.orders.first.orderId;
    service.removeOrder(id);

    expect(service.orderCount, 0);
    expect(service.findOrderById(id), isNull);
  });
}
