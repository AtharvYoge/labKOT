import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/order_item.dart';
import 'package:restaurant_pos/models/order_status.dart';
import 'package:restaurant_pos/models/table_status.dart';
import 'package:restaurant_pos/services/order_service.dart';
import 'package:restaurant_pos/utils/operations_snapshot.dart';

import 'support/test_database.dart';

void main() {
  setUpAll(configureTestDatabase);

  setUp(() async {
    await resetTestDatabase();
  });

  test('OperationsSnapshot derives live floor and kitchen metrics', () async {
    final service = OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;

    await service.addOrder(
      tableNumber: 1,
      items: const [OrderItem(name: 'Tea', quantity: 1, unitPrice: 40)],
    );
    await service.updateKitchenStatus(
      service.orders.first.orderId,
      OrderStatus.preparing,
    );

    final snapshot = OperationsSnapshot.from(service);

    expect(snapshot.activeOrders, 1);
    expect(snapshot.activeTables, greaterThan(0));
    expect(snapshot.kitchenPreparing, 1);
    expect(snapshot.statusCounts[TableStatus.preparing], 1);
    expect(snapshot.pendingBills, 0);

    service.dispose();
  });

  test('OperationsSnapshot pending bills use live billing queue only', () async {
    final service = OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;

    await service.addOrder(
      tableNumber: 2,
      items: const [OrderItem(name: 'Soup', quantity: 2, unitPrice: 100)],
    );
    final orderId = service.orders.first.orderId;
    await service.updateKitchenStatus(orderId, OrderStatus.ready);
    await service.markFoodDelivered(2);
    await service.markBillRequested(2);

    final snapshot = OperationsSnapshot.from(service);
    expect(snapshot.pendingBills, 1);
    expect(snapshot.pendingAmount, greaterThan(0));
    expect(snapshot.oldestBillingTable?.number, 2);
    expect(
      snapshot.attentionItems.any((i) => i.message.contains('bill')),
      isTrue,
    );

    service.dispose();
  });
}
