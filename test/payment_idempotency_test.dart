import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/order_item.dart';
import 'package:restaurant_pos/models/order_status.dart';
import 'package:restaurant_pos/models/sale.dart';
import 'package:restaurant_pos/models/table_status.dart';
import 'package:restaurant_pos/services/database/sale_repository.dart';
import 'package:restaurant_pos/services/order_service.dart';

import 'support/test_database.dart';

void main() {
  group('completePayment idempotency', () {
    late OrderService service;
    late SaleRepository sales;

    setUpAll(configureTestDatabase);

    setUp(() async {
      await resetTestDatabase();
      service = OrderService.local(enablePolling: false, resetOnStart: true);
      await service.initialized;
      sales = SaleRepository();
    });

    tearDown(() => service.dispose());

    Future<void> prepareBilling(int table) async {
      await service.addOrder(
        tableNumber: table,
        items: const [
          OrderItem(name: 'Dosa', quantity: 2, unitPrice: 50),
        ],
      );
      final id = service.orders.first.orderId;
      await service.updateKitchenStatus(id, OrderStatus.ready);
      await service.markFoodDelivered(table);
      await service.markBillRequested(table);
      expect(service.statusForTable(table), TableStatus.billing);
    }

    test('sequential double completePayment writes one sale', () async {
      await prepareBilling(2);
      await service.completePayment(2, paymentMethod: 'cash');
      await service.completePayment(2, paymentMethod: 'cash');

      expect(service.statusForTable(2), TableStatus.available);
      expect(service.orders, isEmpty);

      final day =
          await sales.fetchSalesForDate(Sale.formatPaidDate(DateTime.now()));
      final forTable = day.where((s) => s.tableNumber == 2).toList();
      expect(forTable, hasLength(1));
      expect(forTable.single.subtotal, 100);
    });

    test('concurrent completePayment writes one sale', () async {
      await prepareBilling(3);
      await Future.wait([
        service.completePayment(3, paymentMethod: 'upi'),
        service.completePayment(3, paymentMethod: 'upi'),
        service.completePayment(3, paymentMethod: 'upi'),
      ]);

      expect(service.statusForTable(3), TableStatus.available);
      final day =
          await sales.fetchSalesForDate(Sale.formatPaidDate(DateTime.now()));
      expect(day.where((s) => s.tableNumber == 3), hasLength(1));
    });

    test('insertSaleIfAbsent is idempotent on same sale_id', () async {
      final paidAt = DateTime.now();
      final sale = Sale(
        saleId: 'sale_guard_test',
        tableNumber: 9,
        paidAt: paidAt,
        paidDate: Sale.formatPaidDate(paidAt),
        paymentMethod: 'cash',
        subtotal: 10,
        taxAmount: 0.5,
        taxRate: 0.05,
        grandTotal: 10.5,
        itemCount: 1,
        lineCount: 1,
        items: const [],
      );
      // Sale requires items for business use; insert with empty items is ok for guard test
      // but constructor requires items list - empty might fail assert on OrderModel not Sale.
      expect(await sales.insertSaleIfAbsent(sale), isTrue);
      expect(await sales.insertSaleIfAbsent(sale), isFalse);
      final loaded = await sales.fetchSaleById('sale_guard_test');
      expect(loaded, isNotNull);
    });
  });
}
