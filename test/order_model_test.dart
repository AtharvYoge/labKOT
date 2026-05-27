import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/order_item.dart';
import 'package:restaurant_pos/models/order_model.dart';
import 'package:restaurant_pos/models/order_status.dart';

void main() {
  group('OrderItem', () {
    test('lineTotal multiplies price by quantity', () {
      const item = OrderItem(name: 'Pizza', quantity: 2, unitPrice: 10.0);
      expect(item.lineTotal, 20.0);
      expect(item.displayLabel, 'Pizza x2');
    });
  });

  group('OrderModel', () {
    late OrderModel order;

    setUp(() {
      order = OrderModel(
        orderId: 'test-1',
        tableNumber: 5,
        timestamp: DateTime(2026, 5, 25, 12, 30),
        notes: 'Extra napkins',
        items: const [
          OrderItem(name: 'Burger', quantity: 2, unitPrice: 8.5),
          OrderItem(name: 'Fries', quantity: 1, unitPrice: 3.0),
        ],
      );
    });

    test('calculates totalAmount and totalQuantity', () {
      expect(order.totalAmount, 20.0);
      expect(order.totalQuantity, 3);
      expect(order.formattedTotal, '\$20.00');
    });

    test('status helpers work', () {
      expect(order.isNew, isTrue);
      expect(order.isPreparing, isFalse);

      final preparing = order.withStatus(OrderStatus.preparing);
      expect(preparing.isPreparing, isTrue);
      expect(preparing.orderId, order.orderId);

      final served = order.withStatus(OrderStatus.served);
      expect(served.isServed, isTrue);
      expect(served.orderStatus.label, 'Served');
    });

    test('orderStatus extension provides labels and colors', () {
      expect(OrderStatus.newOrder.label, 'New');
      expect(OrderStatus.preparing.label, 'Preparing');
      expect(OrderStatus.ready.label, 'Ready');
      expect(OrderStatus.served.label, 'Served');
      expect(OrderStatus.served.sortPriority, greaterThan(OrderStatus.ready.sortPriority));
    });

    test('itemSummaryLines lists each line', () {
      expect(order.itemSummaryLines().length, 2);
      expect(order.itemSummaryLines().first, contains('Burger x2'));
    });
  });
}
