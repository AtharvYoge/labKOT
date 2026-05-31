import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/order_item.dart';
import 'package:restaurant_pos/models/order_status.dart';
import 'package:restaurant_pos/models/table_status.dart';
import 'package:restaurant_pos/services/order_service.dart';

void main() {
  test('addOrder stores order and notifies listeners', () async {
    final service = OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;
    var notified = false;
    service.addListener(() => notified = true);

    await service.addOrder(
      tableNumber: 2,
      items: const [
        OrderItem(name: 'Pizza', quantity: 1, unitPrice: 12.99),
      ],
      notes: 'Extra cheese',
    );

    expect(service.orders.length, 1);
    expect(service.statusForTable(2), TableStatus.occupied);
    expect(notified, isTrue);
    service.dispose();
  });

  test('kitchen status updates sync table through ready', () async {
    final service = OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;
    await service.addOrder(
      tableNumber: 1,
      items: const [OrderItem(name: 'Pizza', quantity: 1, unitPrice: 10)],
    );

    final orderId = service.orders.first.orderId;
    await service.updateKitchenStatus(orderId, OrderStatus.preparing);
    expect(service.statusForTable(1), TableStatus.preparing);

    await service.updateKitchenStatus(orderId, OrderStatus.ready);
    expect(service.statusForTable(1), TableStatus.ready);
    expect(service.kitchenOrders.length, 1);
    expect(service.orders.first.readyAt, isNotNull);
    service.dispose();
  });

  test('full table lifecycle to available', () async {
    final service = OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;
    await service.addOrder(
      tableNumber: 5,
      items: const [OrderItem(name: 'Tea', quantity: 1, unitPrice: 3)],
    );

    final orderId = service.orders.first.orderId;
    await service.updateKitchenStatus(orderId, OrderStatus.ready);
    await service.markFoodDelivered(5);
    expect(service.statusForTable(5), TableStatus.dining);
    expect(service.kitchenOrders, isEmpty);
    expect(service.activeOrderForTable(5)?.diningStartedAt, isNotNull);

    await service.markBillRequested(5);
    expect(service.statusForTable(5), TableStatus.billing);
    expect(service.activeOrderForTable(5)?.billRequestedAt, isNotNull);

    await service.completePayment(5);
    expect(service.statusForTable(5), TableStatus.available);
    expect(service.orders, isEmpty);
    service.dispose();
  });

  test('dining and billing states are not overwritten by order sync', () async {
    final service = OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;
    await service.addOrder(
      tableNumber: 3,
      items: const [OrderItem(name: 'Soup', quantity: 1, unitPrice: 5)],
    );
    final orderId = service.orders.first.orderId;
    await service.updateKitchenStatus(orderId, OrderStatus.ready);
    await service.markFoodDelivered(3);

    await service.updateKitchenStatus(orderId, OrderStatus.preparing);
    expect(service.statusForTable(3), TableStatus.dining);
    service.dispose();
  });

  test('completePayment only works from billing', () async {
    final service = OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;
    await service.addOrder(
      tableNumber: 4,
      items: const [OrderItem(name: 'A', quantity: 1, unitPrice: 1)],
    );
    await service.completePayment(4);
    expect(service.statusForTable(4), TableStatus.occupied);
    service.dispose();
  });

  test('ready status creates waiter notification', () async {
    final service = OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;
    await service.addOrder(
      tableNumber: 9,
      items: const [OrderItem(name: 'Coffee', quantity: 1, unitPrice: 4)],
    );
    final orderId = service.orders.first.orderId;

    await service.updateKitchenStatus(orderId, OrderStatus.ready);
    final notifications = service.consumeWaiterNotifications();

    expect(notifications.length, 1);
    expect(notifications.first.message, contains('Table 9'));
    expect(service.consumeWaiterNotifications(), isEmpty);
    service.dispose();
  });
}
