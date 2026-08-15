import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/sale.dart';
import 'package:restaurant_pos/models/sale_item.dart';
import 'package:restaurant_pos/services/database/sale_repository.dart';
import 'package:restaurant_pos/services/order_service.dart';
import 'package:restaurant_pos/utils/payment_method_label.dart';

import 'support/test_database.dart';

void main() {
  setUpAll(configureTestDatabase);

  late SaleRepository sales;

  setUp(() async {
    await resetTestDatabase();
    final service = OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;
    service.dispose();
    sales = SaleRepository();
  });

  Future<void> seedSale({
    required String id,
    required DateTime paidAt,
    required String method,
    required double subtotal,
    required double tax,
    required double grand,
    int itemCount = 1,
  }) async {
    await sales.insertSale(
      Sale(
        saleId: id,
        tableNumber: 1,
        paidAt: paidAt,
        paidDate: Sale.formatPaidDate(paidAt),
        paymentMethod: method,
        subtotal: subtotal,
        taxAmount: tax,
        taxRate: 0.05,
        grandTotal: grand,
        itemCount: itemCount,
        lineCount: 1,
        items: [
          SaleItem(
            name: 'Item',
            quantity: itemCount,
            unitPrice: subtotal / itemCount,
            lineTotal: subtotal,
          ),
        ],
      ),
    );
  }

  group('paymentMethodLabel', () {
    test('maps known methods', () {
      expect(paymentMethodLabel('cash'), 'Cash');
      expect(paymentMethodLabel('upi'), 'UPI');
      expect(paymentMethodLabel('card'), 'Card');
    });

    test('renders unknown methods safely', () {
      expect(paymentMethodLabel('wallet'), 'Wallet');
      expect(paymentMethodLabel(''), 'Unknown');
    });
  });

  group('SaleRepository analytics', () {
    test('empty day summary is zero', () async {
      final summary = await sales.fetchDailySummary('2099-01-01');
      expect(summary.isEmpty, isTrue);
      expect(summary.revenue, 0);
      expect(summary.orderCount, 0);
      expect(summary.averageBill, 0);
    });

    test('daily summary computes averages and extremes', () async {
      final day = DateTime(2026, 7, 18, 10);
      await seedSale(
        id: 's1',
        paidAt: day,
        method: 'cash',
        subtotal: 100,
        tax: 5,
        grand: 105,
      );
      await seedSale(
        id: 's2',
        paidAt: day.add(const Duration(hours: 1)),
        method: 'upi',
        subtotal: 200,
        tax: 10,
        grand: 210,
      );

      final summary =
          await sales.fetchDailySummary(Sale.formatPaidDate(day));
      expect(summary.orderCount, 2);
      expect(summary.revenue, 315);
      expect(summary.subtotal, 300);
      expect(summary.taxCollected, 15);
      expect(summary.averageBill, 157.5);
      expect(summary.highestBill, 210);
      expect(summary.lowestBill, 105);
    });

    test('payment breakdown includes percentages and counts', () async {
      final day = DateTime(2026, 7, 19, 12);
      await seedSale(
        id: 'p1',
        paidAt: day,
        method: 'cash',
        subtotal: 100,
        tax: 5,
        grand: 100,
      );
      await seedSale(
        id: 'p2',
        paidAt: day.add(const Duration(minutes: 5)),
        method: 'cash',
        subtotal: 100,
        tax: 5,
        grand: 100,
      );
      await seedSale(
        id: 'p3',
        paidAt: day.add(const Duration(minutes: 10)),
        method: 'upi',
        subtotal: 200,
        tax: 10,
        grand: 200,
      );

      final rows =
          await sales.fetchPaymentBreakdown(Sale.formatPaidDate(day));
      expect(rows.length, 2);
      final byMethod = {for (final r in rows) r.method: r};
      expect(byMethod['cash']!.transactionCount, 2);
      expect(byMethod['cash']!.revenue, 200);
      expect(byMethod['cash']!.percentage, 50);
      expect(byMethod['upi']!.transactionCount, 1);
      expect(byMethod['upi']!.percentage, 50);
    });

    test('monthly calendar aggregates by day', () async {
      await seedSale(
        id: 'c1',
        paidAt: DateTime(2026, 7, 1, 9),
        method: 'card',
        subtotal: 100,
        tax: 5,
        grand: 105,
      );
      await seedSale(
        id: 'c2',
        paidAt: DateTime(2026, 7, 1, 18),
        method: 'cash',
        subtotal: 200,
        tax: 10,
        grand: 210,
      );
      await seedSale(
        id: 'c3',
        paidAt: DateTime(2026, 7, 27, 12),
        method: 'upi',
        subtotal: 500,
        tax: 25,
        grand: 525,
      );
      await seedSale(
        id: 'c4',
        paidAt: DateTime(2026, 8, 1, 12),
        method: 'cash',
        subtotal: 50,
        tax: 2.5,
        grand: 52.5,
      );

      final july = await sales.fetchMonthlyCalendar(year: 2026, month: 7);
      expect(july.keys.toSet(), {1, 27});
      expect(july[1]!.revenue, 315);
      expect(july[1]!.orderCount, 2);
      expect(july[27]!.revenue, 525);
      expect(july.containsKey(2), isFalse);

      final august = await sales.fetchMonthlyCalendar(year: 2026, month: 8);
      expect(august[1]!.orderCount, 1);
    });

    test('sale headers omit line items until detail fetch', () async {
      final day = DateTime(2026, 7, 20, 14);
      await seedSale(
        id: 'h1',
        paidAt: day,
        method: 'cash',
        subtotal: 80,
        tax: 4,
        grand: 84,
        itemCount: 2,
      );

      final headers =
          await sales.fetchSaleHeadersForDate(Sale.formatPaidDate(day));
      expect(headers.length, 1);
      expect(headers.first.items, isEmpty);
      expect(headers.first.grandTotal, 84);

      final detail = await sales.fetchSaleById('h1');
      expect(detail!.items.length, 1);
      expect(detail.items.first.lineTotal, 80);
    });
  });
}
