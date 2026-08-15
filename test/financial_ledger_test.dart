import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:restaurant_pos/models/order_item.dart';
import 'package:restaurant_pos/models/order_status.dart';
import 'package:restaurant_pos/models/sale.dart';
import 'package:restaurant_pos/models/sale_item.dart';
import 'package:restaurant_pos/models/table_status.dart';
import 'package:restaurant_pos/services/configuration/configuration_service.dart';
import 'package:restaurant_pos/services/database/database_service.dart';
import 'package:restaurant_pos/services/database/sale_repository.dart';
import 'package:restaurant_pos/services/order_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/test_database.dart';

void main() {
  setUpAll(configureTestDatabase);

  group('Sale model', () {
    test('formatPaidDate uses local calendar day', () {
      final paidAt = DateTime(2026, 7, 18, 15, 30);
      expect(Sale.formatPaidDate(paidAt), '2026-07-18');
    });

    test('round-trips through toMap/fromMap', () {
      final paidAt = DateTime(2026, 7, 18, 12, 0);
      final sale = Sale(
        saleId: 'sale_1',
        orderId: 'order_1',
        tableNumber: 3,
        paidAt: paidAt,
        paidDate: Sale.formatPaidDate(paidAt),
        paymentMethod: 'upi',
        subtotal: 100,
        taxAmount: 5,
        taxRate: 0.05,
        grandTotal: 105,
        itemCount: 2,
        lineCount: 1,
        items: const [
          SaleItem(
            name: 'Tea',
            quantity: 2,
            unitPrice: 50,
            lineTotal: 100,
          ),
        ],
      );

      final restored = Sale.fromMap(sale.toMap(), items: sale.items);
      expect(restored.saleId, sale.saleId);
      expect(restored.paymentMethod, 'upi');
      expect(restored.grandTotal, 105);
      expect(restored.paidDate, '2026-07-18');
      expect(restored.items.first.lineTotal, 100);
    });
  });

  group('Schema migration v1 → v2', () {
    test('onUpgrade creates sales ledger without wiping operational tables',
        () async {
      final dir = await Directory.systemTemp.createTemp('labkot_mig_');
      final path = p.join(dir.path, 'migrate.db');
      addTearDown(() async {
        await dir.delete(recursive: true);
      });

      final v1 = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) async {
            await DatabaseService.createV1OperationalSchema(db);
          },
        ),
      );
      await v1.insert('restaurant_tables', {
        'table_number': 1,
        'table_id': 1,
        'seats': 4,
        'status': 'available',
        'waiter_id': 'waiter-1',
        'updated_at': 1,
      });
      await v1.insert('orders', {
        'order_id': 'keep-me',
        'table_number': 1,
        'notes': null,
        'order_status': 'newOrder',
        'created_at': 1,
        'ready_at': null,
        'dining_started_at': null,
        'bill_requested_at': null,
        'updated_at': 1,
      });
      await v1.close();

      final v2 = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 2,
          onUpgrade: (db, oldVersion, newVersion) async {
            if (oldVersion < 2) {
              await DatabaseService.createV2SalesLedgerSchema(db);
            }
          },
        ),
      );

      final tables = await v2.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' ORDER BY name",
      );
      final names = tables.map((r) => r['name'] as String).toSet();
      expect(names.contains('sales'), isTrue);
      expect(names.contains('sale_items'), isTrue);

      final orders = await v2.query('orders');
      expect(orders.length, 1);
      expect(orders.first['order_id'], 'keep-me');

      final seededTables = await v2.query('restaurant_tables');
      expect(seededTables.length, 1);

      await v2.close();
    });

    test('fresh onCreate at v2 includes sales tables', () async {
      final dir = await Directory.systemTemp.createTemp('labkot_create_');
      final path = p.join(dir.path, 'fresh.db');
      addTearDown(() async {
        await dir.delete(recursive: true);
      });

      final db = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: (db, version) async {
            await DatabaseService.createV1OperationalSchema(db);
            await DatabaseService.createV2SalesLedgerSchema(db);
          },
        ),
      );

      final salesCols = await db.rawQuery('PRAGMA table_info(sales)');
      final colNames = salesCols.map((c) => c['name'] as String).toSet();
      expect(colNames.contains('grand_total'), isTrue);
      expect(colNames.contains('tax_rate'), isTrue);
      expect(colNames.contains('paid_date'), isTrue);
      expect(colNames.contains('discount_amount'), isTrue);

      await db.close();
    });
  });

  group('SaleRepository', () {
    late OrderService service;
    late SaleRepository sales;

    setUp(() async {
      await resetTestDatabase();
      service = OrderService.local(enablePolling: false, resetOnStart: true);
      await service.initialized;
      sales = SaleRepository();
    });

    tearDown(() {
      service.dispose();
    });

    test('insertSale persists header and items', () async {
      final paidAt = DateTime.now();
      final sale = Sale(
        saleId: 'sale_repo_${paidAt.millisecondsSinceEpoch}',
        tableNumber: 1,
        paidAt: paidAt,
        paidDate: Sale.formatPaidDate(paidAt),
        paymentMethod: 'cash',
        subtotal: 20,
        taxAmount: 1,
        taxRate: 0.05,
        grandTotal: 21,
        itemCount: 1,
        lineCount: 1,
        items: const [
          SaleItem(
            name: 'Coffee',
            quantity: 1,
            unitPrice: 20,
            lineTotal: 20,
          ),
        ],
      );

      await sales.insertSale(sale);
      final loaded = await sales.fetchSaleById(sale.saleId);
      expect(loaded, isNotNull);
      expect(loaded!.grandTotal, 21);
      expect(loaded.items.length, 1);
      expect(loaded.items.first.name, 'Coffee');
    });

    test('date and payment-method aggregates work', () async {
      final paidAt = DateTime.now();
      final paidDate = Sale.formatPaidDate(paidAt);
      await sales.insertSale(
        Sale(
          saleId: 'agg_cash_${paidAt.millisecondsSinceEpoch}',
          tableNumber: 2,
          paidAt: paidAt,
          paidDate: paidDate,
          paymentMethod: 'cash',
          subtotal: 100,
          taxAmount: 5,
          taxRate: 0.05,
          grandTotal: 105,
          itemCount: 1,
          lineCount: 1,
          items: const [
            SaleItem(
              name: 'A',
              quantity: 1,
              unitPrice: 100,
              lineTotal: 100,
            ),
          ],
        ),
      );
      await sales.insertSale(
        Sale(
          saleId: 'agg_upi_${paidAt.millisecondsSinceEpoch + 1}',
          tableNumber: 3,
          paidAt: paidAt.add(const Duration(seconds: 1)),
          paidDate: paidDate,
          paymentMethod: 'upi',
          subtotal: 200,
          taxAmount: 10,
          taxRate: 0.05,
          grandTotal: 210,
          itemCount: 1,
          lineCount: 1,
          items: const [
            SaleItem(
              name: 'B',
              quantity: 1,
              unitPrice: 200,
              lineTotal: 200,
            ),
          ],
        ),
      );

      expect(await sales.sumGrandTotalForDate(paidDate), 315);
      expect(await sales.countSalesForDate(paidDate), 2);
      final byMethod = await sales.sumByPaymentMethodForDate(paidDate);
      expect(byMethod['cash'], 105);
      expect(byMethod['upi'], 210);
    });
  });

  group('Atomic completePayment ledger', () {
    late OrderService service;
    late SaleRepository sales;

    setUp(() async {
      await resetTestDatabase();
      service = OrderService.local(enablePolling: false, resetOnStart: true);
      await service.initialized;
      sales = SaleRepository();
    });

    tearDown(() {
      service.dispose();
    });

    Future<void> runToBilling(int table, List<OrderItem> items) async {
      await service.addOrder(tableNumber: table, items: items);
      final orderId = service.orders.first.orderId;
      await service.updateKitchenStatus(orderId, OrderStatus.ready);
      await service.markFoodDelivered(table);
      await service.markBillRequested(table);
    }

    test('payment creates immutable sale then clears operational orders',
        () async {
      await runToBilling(7, const [
        OrderItem(name: 'Pizza', quantity: 2, unitPrice: 100),
        OrderItem(name: 'Coke', quantity: 1, unitPrice: 40),
      ]);

      await service.completePayment(7, paymentMethod: 'card');

      expect(service.statusForTable(7), TableStatus.available);
      expect(service.orders, isEmpty);

      final paidDate = Sale.formatPaidDate(DateTime.now());
      final daySales = await sales.fetchSalesForDate(paidDate);
      expect(daySales, isNotEmpty);
      final sale = daySales.last;
      expect(sale.tableNumber, 7);
      expect(sale.paymentMethod, 'card');
      expect(sale.subtotal, 240);
      expect(sale.taxRate, 0.05);
      expect(sale.taxAmount, closeTo(12, 0.001));
      expect(sale.grandTotal, closeTo(252, 0.001));
      expect(sale.itemCount, 3);
      expect(sale.lineCount, 2);
      expect(sale.items.map((i) => i.name), containsAll(['Pizza', 'Coke']));
      expect(sale.items.firstWhere((i) => i.name == 'Pizza').lineTotal, 200);
    });

    test('failed transaction rolls back sale and operational state', () async {
      await runToBilling(8, const [
        OrderItem(name: 'Soup', quantity: 1, unitPrice: 50),
      ]);
      expect(service.statusForTable(8), TableStatus.billing);

      final db = await DatabaseService.instance.database;
      final paidAt = DateTime.now();
      final sale = Sale(
        saleId: 'rollback_${paidAt.millisecondsSinceEpoch}',
        tableNumber: 8,
        paidAt: paidAt,
        paidDate: Sale.formatPaidDate(paidAt),
        paymentMethod: 'cash',
        subtotal: 50,
        taxAmount: 2.5,
        taxRate: 0.05,
        grandTotal: 52.5,
        itemCount: 1,
        lineCount: 1,
        items: const [
          SaleItem(
            name: 'Soup',
            quantity: 1,
            unitPrice: 50,
            lineTotal: 50,
          ),
        ],
      );

      await expectLater(
        db.transaction((txn) async {
          await SaleRepository().insertSale(sale, executor: txn);
          throw StateError('forced failure');
        }),
        throwsA(isA<StateError>()),
      );

      expect(await sales.fetchSaleById(sale.saleId), isNull);

      // Operational rows still present — payment path not committed.
      final orders = await db.query('orders', where: 'table_number = ?', whereArgs: [8]);
      expect(orders, isNotEmpty);
      final table = await db.query(
        'restaurant_tables',
        where: 'table_number = ?',
        whereArgs: [8],
      );
      expect(table.first['status'], TableStatus.billing.name);
    });

    test('ledger tax rate follows Studio restaurant.taxPercent', () async {
      await ConfigurationService.instance.updateRestaurant(
        ConfigurationService.instance.restaurant.copyWith(taxPercent: 18),
      );
      expect(ConfigurationService.instance.taxRate, closeTo(0.18, 0.0001));

      await runToBilling(9, const [
        OrderItem(name: 'Thali', quantity: 1, unitPrice: 100),
      ]);
      await service.completePayment(9, paymentMethod: 'upi');

      final paidDate = Sale.formatPaidDate(DateTime.now());
      final sale = (await sales.fetchSalesForDate(paidDate)).last;
      expect(sale.taxRate, closeTo(0.18, 0.0001));
      expect(sale.taxAmount, closeTo(18, 0.001));
      expect(sale.grandTotal, closeTo(118, 0.001));
    });
  });
}
