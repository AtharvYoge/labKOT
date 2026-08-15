import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:restaurant_pos/models/billing/payment_method.dart';
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/models/order_item.dart';
import 'package:restaurant_pos/models/order_model.dart';
import 'package:restaurant_pos/models/order_status.dart';
import 'package:restaurant_pos/models/printing/kitchen_print_job.dart';
import 'package:restaurant_pos/models/printing/print_document.dart';
import 'package:restaurant_pos/models/printing/printer_types.dart';
import 'package:restaurant_pos/models/restaurant_table.dart';
import 'package:restaurant_pos/models/table_status.dart';
import 'package:restaurant_pos/runtime/runtime.dart';
import 'package:restaurant_pos/services/configuration/configuration_service.dart';
import 'package:restaurant_pos/services/database/database_service.dart';
import 'package:restaurant_pos/services/database/print_job_repository.dart';
import 'package:restaurant_pos/services/order_service.dart';
import 'package:restaurant_pos/services/printing/kitchen_print_service.dart';
import 'package:restaurant_pos/services/printing/print_history_service.dart';
import 'package:restaurant_pos/services/printing/printer_management_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/test_database.dart';

void main() {
  group('Schema migration v8 → v9', () {
    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    test('onUpgrade creates print job tables without wiping sales', () async {
      final dir = await Directory.systemTemp.createTemp('labkot_print_mig_');
      final path = p.join(dir.path, 'migrate.db');
      addTearDown(() async {
        await dir.delete(recursive: true);
      });

      final v8 = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 8,
          onCreate: (db, version) async {
            await DatabaseService.createV1OperationalSchema(db);
            await DatabaseService.createV2SalesLedgerSchema(db);
            await DatabaseService.createV3ConfigurationSchema(db);
            await DatabaseService.createV4OrderItemCategorySchema(db);
            await DatabaseService.createV5OrderItemCourseSchema(db);
            await DatabaseService.createV6CloudBackupSchema(db);
            await DatabaseService.createV7MultiLocationSchema(db);
            await DatabaseService.createV8StaffAuthSchema(db);
          },
        ),
      );
      await v8.insert('sales', {
        'sale_id': 'sale_keep',
        'order_id': 'ord_1',
        'table_number': 1,
        'paid_at': DateTime(2026, 8, 15).millisecondsSinceEpoch,
        'paid_date': '2026-08-15',
        'payment_method': 'cash',
        'subtotal': 10,
        'tax_amount': 0.5,
        'tax_rate': 0.05,
        'grand_total': 10.5,
        'item_count': 1,
        'line_count': 1,
        'discount_amount': 0,
        'tip_amount': 0,
        'created_at': DateTime(2026, 8, 15).millisecondsSinceEpoch,
      });
      await v8.close();

      final v9 = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 9,
          onUpgrade: (db, oldVersion, newVersion) async {
            if (oldVersion < 9 && newVersion >= 9) {
              await DatabaseService.createV9PrintJobSchema(db);
            }
          },
        ),
      );
      final tables = await v9.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table'",
      );
      final names = tables.map((r) => r['name']).toSet();
      expect(names, contains('kitchen_print_jobs'));
      expect(names, contains('print_history'));
      expect(names, contains('sales'));
      final sales = await v9.query('sales');
      expect(sales, hasLength(1));
      expect(sales.first['sale_id'], 'sale_keep');
      await v9.close();
    });
  });

  group('Print job / history persistence', () {
    late PrinterManagementService management;
    late PrintHistoryService history;
    late KitchenPrintService kitchen;

    setUpAll(configureTestDatabase);

    setUp(() async {
      await resetTestDatabase();
      management = PrinterManagementService();
      management.resetForTesting();
      history = PrintHistoryService(management: management);
      history.resetForTesting();
      kitchen = KitchenPrintService(
        management: management,
        history: history,
      );
      kitchen.resetForTesting();

      final boot =
          OrderService.local(enablePolling: false, resetOnStart: true);
      await boot.initialized;
      boot.dispose();
      await ConfigurationService.instance.initialize(isOwner: true);
      RuntimeBootstrap.resetForTesting();
      RuntimeBootstrap.ensureInitialized();
    });

    test('receipt history survives restoreFromStore', () async {
      await ConfigurationService.instance.updatePrinters(
        PrinterPreferences.defaults().remember(
          const SavedPrinter(
            id: 'sim-receipt-1',
            displayName: 'Sim Receipt',
            role: PrinterRole.receipt,
          ),
        ),
      );
      management.ensureAdapterFor(
        const SavedPrinter(
          id: 'sim-receipt-1',
          displayName: 'Sim Receipt',
          role: PrinterRole.receipt,
        ),
      );

      const table = RestaurantTable(
        id: 2,
        number: 2,
        seats: 4,
        status: TableStatus.billing,
      );
      final order = OrderModel(
        orderId: 'ord-persist-1',
        tableNumber: 2,
        items: const [OrderItem(name: 'Tea', quantity: 1, unitPrice: 40)],
        timestamp: DateTime(2026, 8, 15, 11),
        orderStatus: OrderStatus.ready,
      );
      final printed = await history.deliverReceipt(
        table: table,
        order: order,
        paymentMethod: PaymentMethod.cash,
      );
      expect(printed.status, KitchenPrintJobStatus.printed);

      await Future<void>.delayed(const Duration(milliseconds: 30));
      history.resetForTesting();
      expect(history.entries, isEmpty);

      await history.restoreFromStore();
      expect(history.entries, isNotEmpty);
      expect(history.entries.first.orderId, 'ord-persist-1');
      expect(history.entries.first.kind, PrintJobKind.receipt);
    });

    test('failed kitchen jobs restore into the retry queue', () async {
      await ConfigurationService.instance.updateFeatures(
        ConfigurationService.instance.features.withFlag('kitchenPrinter', true),
      );
      await ConfigurationService.instance.updatePrinters(
        PrinterPreferences.defaults().remember(
          const SavedPrinter(
            id: 'sim-kitchen-1',
            displayName: 'Sim Kitchen',
            role: PrinterRole.kitchen,
          ),
        ),
      );
      management.ensureAdapterFor(
        const SavedPrinter(
          id: 'sim-kitchen-1',
          displayName: 'Sim Kitchen',
          role: PrinterRole.kitchen,
        ),
      );

      final repo = PrintJobRepository();
      final failed = KitchenPrintJob(
        id: 'kot-persist-fail',
        orderId: 'ord-kot-1',
        tableNumber: 4,
        createdAt: DateTime(2026, 8, 15, 11),
        printerId: 'sim-kitchen-1',
        itemsSnapshot: const [
          OrderItem(name: 'Burger', quantity: 1, unitPrice: 120),
        ],
        status: KitchenPrintJobStatus.failed,
        attempts: 3,
        maxAttempts: 3,
        lastError: 'offline',
        textPreview: '1x Burger',
      );
      await repo.upsertKitchenJob(failed);

      kitchen.resetForTesting();
      expect(kitchen.jobs, isEmpty);
      await kitchen.restoreFromStore();
      expect(kitchen.jobs, isNotEmpty);
      expect(kitchen.jobs.first.id, 'kot-persist-fail');
      expect(kitchen.jobs.first.status, KitchenPrintJobStatus.failed);
      expect(kitchen.jobs.first.canRetry, isTrue);
    });
  });
}
