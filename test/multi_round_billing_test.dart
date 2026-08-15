import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/billing/table_check.dart';
import 'package:restaurant_pos/models/order_item.dart';
import 'package:restaurant_pos/models/order_model.dart';
import 'package:restaurant_pos/models/order_status.dart';
import 'package:restaurant_pos/models/table_status.dart';
import 'package:restaurant_pos/services/database/sale_repository.dart';
import 'package:restaurant_pos/services/order_service.dart';
import 'package:restaurant_pos/models/sale.dart';

import 'support/test_database.dart';

void main() {
  group('TableCheck', () {
    test('aggregates all unpaid rounds for a table', () {
      final t0 = DateTime(2026, 8, 1, 12);
      final orders = [
        OrderModel(
          orderId: 'a',
          tableNumber: 3,
          items: const [
            OrderItem(name: 'Tea', quantity: 1, unitPrice: 40),
          ],
          timestamp: t0,
          orderStatus: OrderStatus.ready,
        ),
        OrderModel(
          orderId: 'b',
          tableNumber: 3,
          items: const [
            OrderItem(name: 'Samosa', quantity: 2, unitPrice: 30),
          ],
          timestamp: t0.add(const Duration(minutes: 10)),
          orderStatus: OrderStatus.ready,
        ),
        OrderModel(
          orderId: 'c',
          tableNumber: 9,
          items: const [
            OrderItem(name: 'Other', quantity: 1, unitPrice: 99),
          ],
          timestamp: t0,
        ),
      ];

      final check = TableCheck.forTable(orders, 3);
      expect(check.roundCount, 2);
      expect(check.subtotal, 100);
      expect(check.finalTotal(rate: 0.05), closeTo(105, 0.001));
      expect(check.billingView.items, hasLength(2));
      expect(check.billingView.orderId, '2 rounds');

      final sale = check.toSale(
        paidAt: t0.add(const Duration(hours: 1)),
        paymentMethod: 'upi',
        taxRate: 0.05,
      )!;
      expect(sale.subtotal, 100);
      expect(sale.grandTotal, closeTo(105, 0.001));
      expect(sale.saleId, check.paymentSaleId);
      expect(sale.orderId, 'a,b');
      expect(sale.lineCount, 2);
    });

    test('paymentSaleId is stable for the same unpaid set', () {
      final t0 = DateTime(2026, 8, 1, 12);
      final orders = [
        OrderModel(
          orderId: 'z',
          tableNumber: 1,
          items: const [OrderItem(name: 'A', quantity: 1, unitPrice: 10)],
          timestamp: t0,
        ),
        OrderModel(
          orderId: 'a',
          tableNumber: 1,
          items: const [OrderItem(name: 'B', quantity: 1, unitPrice: 10)],
          timestamp: t0.add(const Duration(seconds: 1)),
        ),
      ];
      final a = TableCheck.forTable(orders, 1).paymentSaleId;
      final b = TableCheck.forTable(orders.reversed, 1).paymentSaleId;
      expect(a, b);
    });
  });

  group('Multi-round billing SoT', () {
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

    Future<void> sendRound(int table, List<OrderItem> items) async {
      await service.addOrder(tableNumber: table, items: items);
      final id = service.orders
          .where((o) => o.tableNumber == table)
          .last
          .orderId;
      await service.updateKitchenStatus(id, OrderStatus.ready);
    }

    test('UI check total matches ledger sale for two kitchen rounds', () async {
      await sendRound(4, const [
        OrderItem(name: 'Burger', quantity: 1, unitPrice: 100),
      ]);
      await service.markFoodDelivered(4);
      await sendRound(4, const [
        OrderItem(name: 'Fries', quantity: 2, unitPrice: 50),
      ]);
      await service.markBillRequested(4);
      expect(service.statusForTable(4), TableStatus.billing);

      // Round helpers still expose a single order; billing uses the full check.
      expect(service.activeOrderForTable(4), isNotNull);
      expect(service.unpaidOrdersForTable(4), hasLength(2));

      final check = service.tableCheckFor(4)!;
      expect(check.roundCount, 2);
      expect(check.subtotal, 200);
      final uiTotal = check.finalTotal(rate: 0.05);

      await service.completePayment(4, paymentMethod: 'cash');

      final daySales =
          await sales.fetchSalesForDate(Sale.formatPaidDate(DateTime.now()));
      expect(daySales, isNotEmpty);
      final sale = daySales.last;
      expect(sale.tableNumber, 4);
      expect(sale.subtotal, 200);
      expect(sale.grandTotal, closeTo(uiTotal, 0.001));
      expect(sale.itemCount, 3);
      expect(sale.lineCount, 2);
      expect(sale.items.map((i) => i.name), containsAll(['Burger', 'Fries']));
    });
  });
}
