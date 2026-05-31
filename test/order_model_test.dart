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
    });

    test('billing helpers calculate gst and final total', () {
      expect(order.gstAmount(rate: 0.05), 1.0);
      expect(order.finalTotal(rate: 0.05), 21.0);
      expect(order.formattedFinalTotal(rate: 0.05), '\$21.00');
    });

    test('diningDuration uses diningStartedAt', () {
      final diningOrder = order.copyWith(
        diningStartedAt: DateTime(2026, 5, 25, 12, 0),
      );
      final duration = diningOrder.diningDuration(DateTime(2026, 5, 25, 12, 45));
      expect(duration, const Duration(minutes: 45));
    });

    test('orderStatus extension provides kitchen labels', () {
      expect(OrderStatusX.kitchenStatuses.length, 3);
      expect(OrderStatus.ready.label, 'Ready');
    });

    test('itemSummaryLines lists each line', () {
      expect(order.itemSummaryLines().length, 2);
      expect(order.itemSummaryLines().first, contains('Burger x2'));
    });
  });
}
