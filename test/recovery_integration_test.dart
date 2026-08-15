import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/billing/payment_method.dart';
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/models/configuration/configuration_snapshot.dart';
import 'package:restaurant_pos/models/order_item.dart';
import 'package:restaurant_pos/models/order_model.dart';
import 'package:restaurant_pos/models/order_status.dart';
import 'package:restaurant_pos/models/printing/kitchen_print_job.dart';
import 'package:restaurant_pos/models/printing/print_document.dart';
import 'package:restaurant_pos/models/printing/printer_types.dart';
import 'package:restaurant_pos/models/restaurant_table.dart';
import 'package:restaurant_pos/models/sale.dart';
import 'package:restaurant_pos/models/table_status.dart';
import 'package:restaurant_pos/models/hardware/quikot_device_types.dart';
import 'package:restaurant_pos/runtime/runtime_bootstrap.dart';
import 'package:restaurant_pos/services/configuration/configuration_service.dart';
import 'package:restaurant_pos/services/database/database_service.dart';
import 'package:restaurant_pos/services/database/sale_repository.dart';
import 'package:restaurant_pos/services/hardware/quikot_device_management_service.dart';
import 'package:restaurant_pos/services/order_service.dart';
import 'package:restaurant_pos/services/printing/adapters/lan/fake_lan_printer_port.dart';
import 'package:restaurant_pos/services/printing/adapters/lan/lan_printer_adapter.dart';
import 'package:restaurant_pos/services/printing/adapters/stub_printer_adapters.dart';
import 'package:restaurant_pos/services/printing/kitchen_print_service.dart';
import 'package:restaurant_pos/services/printing/print_history_service.dart';
import 'package:restaurant_pos/services/printing/printer_management_service.dart';

import 'support/test_database.dart';

void main() {
  setUpAll(configureTestDatabase);

  setUp(() async {
    await resetTestDatabase();
    resetHardwareSingletonsForTesting();
    RuntimeBootstrap.resetForTesting();
  });

  Future<OrderService> bootLocal() async {
    final service =
        OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;
    return service;
  }

  Future<void> runToBilling(OrderService service, int table) async {
    await service.addOrder(
      tableNumber: table,
      items: const [OrderItem(name: 'Tea', quantity: 2, unitPrice: 40)],
    );
    final id = service.orders.first.orderId;
    await service.updateKitchenStatus(id, OrderStatus.ready);
    await service.markFoodDelivered(table);
    await service.markBillRequested(table);
    expect(service.statusForTable(table), TableStatus.billing);
  }

  group('Configuration recovery', () {
    test('master restart reloads Studio snapshot from SQLite', () async {
      final boot = await bootLocal();
      await ConfigurationService.instance.updateRestaurant(
        ConfigurationService.instance.restaurant.copyWith(
          name: 'After Crash Cafe',
          taxPercent: 12,
        ),
      );
      boot.dispose();

      ConfigurationService.resetInstanceForTesting();
      await ConfigurationService.instance.initialize(isOwner: true);
      expect(ConfigurationService.instance.restaurant.name, 'After Crash Cafe');
      expect(ConfigurationService.instance.restaurant.taxPercent, 12);
      expect(ConfigurationService.instance.taxRate, closeTo(0.12, 0.0001));
    });

    test('owner initialize survives a corrupt restaurant section', () async {
      final boot = await bootLocal();
      boot.dispose();
      final db = await DatabaseService.instance.database;
      await db.update(
        'configuration_sections',
        {'payload_json': '{not-json'},
        where: 'section_key = ?',
        whereArgs: [ConfigurationSectionKey.restaurant],
      );

      ConfigurationService.resetInstanceForTesting();
      await ConfigurationService.instance.initialize(isOwner: true);
      expect(
        ConfigurationService.instance.restaurant.name,
        RestaurantConfiguration.defaults().name,
      );
      expect(ConfigurationService.instance.branding, isNotNull);
    });
  });

  group('Payment recovery', () {
    test('failed receipt print does not roll back the ledger', () async {
      final service = await bootLocal();
      addTearDown(service.dispose);

      await ConfigurationService.instance.updatePrinters(
        PrinterPreferences.defaults().remember(
          const SavedPrinter(
            id: 'sim-receipt-1',
            displayName: 'Receipt',
            role: PrinterRole.receipt,
          ),
        ),
      );
      PrinterManagementService.instance.ensureAdapterFor(
        const SavedPrinter(
          id: 'sim-receipt-1',
          displayName: 'Receipt',
          role: PrinterRole.receipt,
        ),
      );
      final adapter = PrinterManagementService.instance
          .adapterFor('sim-receipt-1')! as StubPrinterAdapter;
      adapter.failNextWrite();

      await runToBilling(service, 5);
      await service.completePayment(5, paymentMethod: 'cash');

      expect(service.statusForTable(5), TableStatus.available);
      expect(service.orders, isEmpty);
      final sales = await SaleRepository().fetchSalesForDate(
        Sale.formatPaidDate(DateTime.now()),
      );
      expect(sales.where((s) => s.tableNumber == 5), hasLength(1));

      final receipts = PrintHistoryService.instance.search(
        kind: PrintJobKind.receipt,
      );
      expect(receipts, isNotEmpty);
      expect(receipts.first.status, KitchenPrintJobStatus.failed);
    });

    test('OrderService restart recovers billing table and pays once', () async {
      var service = await bootLocal();
      await runToBilling(service, 7);
      final orderId = service.orders.first.orderId;
      service.dispose();

      service = OrderService.local(enablePolling: false, resetOnStart: false);
      addTearDown(service.dispose);
      await service.initialized;

      expect(service.findOrderById(orderId), isNotNull);
      expect(service.statusForTable(7), TableStatus.billing);

      await service.completePayment(7, paymentMethod: 'card');
      await service.completePayment(7, paymentMethod: 'card');

      expect(service.statusForTable(7), TableStatus.available);
      final sales = await SaleRepository().fetchSalesForDate(
        Sale.formatPaidDate(DateTime.now()),
      );
      expect(sales.where((s) => s.tableNumber == 7), hasLength(1));
    });
  });

  group('Printer recovery', () {
    test('failed KOT survives crash and retries after printer returns',
        () async {
      final boot = await bootLocal();
      addTearDown(boot.dispose);

      await ConfigurationService.instance.updateFeatures(
        ConfigurationService.instance.features.withFlag('kitchenPrinter', true),
      );
      await ConfigurationService.instance.updatePrinters(
        PrinterPreferences.defaults().remember(
          const SavedPrinter(
            id: 'sim-kitchen-1',
            displayName: 'Expo',
            role: PrinterRole.kitchen,
          ),
        ),
      );
      PrinterManagementService.instance.ensureAdapterFor(
        const SavedPrinter(
          id: 'sim-kitchen-1',
          displayName: 'Expo',
          role: PrinterRole.kitchen,
        ),
      );
      final adapter = PrinterManagementService.instance
          .adapterFor('sim-kitchen-1')! as StubPrinterAdapter;
      adapter.setOnlineForTesting(false);

      await boot.addOrder(
        tableNumber: 1,
        items: const [OrderItem(name: 'Soup', quantity: 1, unitPrice: 90)],
      );
      final order = boot.orders.first;
      expect(
        KitchenPrintService.instance.jobs.any(
          (j) => j.status == KitchenPrintJobStatus.failed,
        ),
        isTrue,
      );

      KitchenPrintService.instance.resetForTesting();
      PrintHistoryService.instance.resetForTesting();
      expect(KitchenPrintService.instance.jobs, isEmpty);

      await KitchenPrintService.instance.restoreFromStore();
      expect(KitchenPrintService.instance.jobs, isNotEmpty);
      expect(
        KitchenPrintService.instance.jobs.first.status,
        KitchenPrintJobStatus.failed,
      );

      adapter.setOnlineForTesting(true);
      await KitchenPrintService.instance.retryAllFailed(
        orderFor: (_) => order,
      );
      expect(KitchenPrintService.instance.failedJobs, isEmpty);
      expect(
        KitchenPrintService.instance.jobs.any(
          (j) => j.status == KitchenPrintJobStatus.printed,
        ),
        isTrue,
      );
    });

    test('LAN adapter recovers a dropped socket on the next write', () async {
      final port = FakeLanPrinterPort();
      final adapter = LanPrinterAdapter(
        id: 'lan-expo',
        displayName: 'Expo LAN',
        host: '10.0.0.40',
        port: 9100,
        portTransport: port,
        connectTimeout: const Duration(milliseconds: 200),
        writeTimeout: const Duration(milliseconds: 200),
      );
      await adapter.connect();
      port.drop(adapter.endpoint);

      final result = await adapter.write(const [0x1B, 0x40, 0x0A]);
      expect(result.accepted, isTrue);
      expect(adapter.reconnectCount, 1);
      await adapter.disconnect();
    });

    test('receipt reprint works after a failed first delivery', () async {
      final boot = await bootLocal();
      addTearDown(boot.dispose);
      await ConfigurationService.instance.updatePrinters(
        PrinterPreferences.defaults().remember(
          const SavedPrinter(
            id: 'sim-receipt-1',
            displayName: 'Receipt',
            role: PrinterRole.receipt,
          ),
        ),
      );
      PrinterManagementService.instance.ensureAdapterFor(
        const SavedPrinter(
          id: 'sim-receipt-1',
          displayName: 'Receipt',
          role: PrinterRole.receipt,
        ),
      );
      final adapter = PrinterManagementService.instance
          .adapterFor('sim-receipt-1')! as StubPrinterAdapter;
      adapter.failNextWrite();

      const table = RestaurantTable(
        id: 2,
        number: 2,
        seats: 4,
        status: TableStatus.billing,
      );
      final order = OrderModel(
        orderId: 'ord-retry-rcp',
        tableNumber: 2,
        items: const [OrderItem(name: 'Tea', quantity: 1, unitPrice: 40)],
        timestamp: DateTime(2026, 8, 15, 12),
        orderStatus: OrderStatus.ready,
      );
      final failed = await PrintHistoryService.instance.deliverReceipt(
        table: table,
        order: order,
        paymentMethod: PaymentMethod.cash,
      );
      expect(failed.status, KitchenPrintJobStatus.failed);

      final reprinted = await PrintHistoryService.instance.reprintReceipt(
        failed.id,
        table: table,
        order: order,
      );
      expect(reprinted.status, KitchenPrintJobStatus.printed);
      expect(reprinted.isReprint, isTrue);
    });

    test('printer adapters rebuild from Studio preferences after crash',
        () async {
      final boot = await bootLocal();
      addTearDown(boot.dispose);
      const saved = SavedPrinter(
        id: 'sim-receipt-1',
        displayName: 'Receipt',
        role: PrinterRole.receipt,
      );
      await ConfigurationService.instance.updatePrinters(
        PrinterPreferences.defaults().remember(saved),
      );
      PrinterManagementService.instance.ensureAdapterFor(saved);
      expect(
        PrinterManagementService.instance.adapterFor('sim-receipt-1'),
        isNotNull,
      );

      PrinterManagementService.instance.resetForTesting();
      expect(
        PrinterManagementService.instance.adapterFor('sim-receipt-1'),
        isNull,
      );

      ConfigurationService.resetInstanceForTesting();
      await ConfigurationService.instance.initialize(isOwner: true);
      final restored =
          ConfigurationService.instance.printers.printerById('sim-receipt-1');
      expect(restored, isNotNull);
      PrinterManagementService.instance.ensureAdapterFor(restored!);
      expect(
        PrinterManagementService.instance.adapterFor('sim-receipt-1'),
        isNotNull,
      );
    });
  });

  group('QuiKOT recovery', () {
    test('paired device survives management reset via Studio prefs', () async {
      final boot = await bootLocal();
      addTearDown(boot.dispose);
      await ConfigurationService.instance.updateFeatures(
        ConfigurationService.instance.features.withFlag('quikotHardware', true),
      );
      final management = QuikotDeviceManagementService.instance;
      await management.discover();
      final paired = await management.pairDevice(
        device: const SavedQuikotDevice(
          id: 'esp32-kitchen-a',
          displayName: 'Kitchen A',
          role: QuikotDeviceRole.kitchenBump,
        ),
      );
      expect(paired.pairingToken, isNotEmpty);

      management.resetForTesting();
      expect(management.adapterFor('esp32-kitchen-a'), isNull);

      ConfigurationService.resetInstanceForTesting();
      await ConfigurationService.instance.initialize(isOwner: true);
      final saved =
          ConfigurationService.instance.quikot.deviceById('esp32-kitchen-a');
      expect(saved, isNotNull);
      expect(saved!.pairingToken, paired.pairingToken);

      await management.pairDevice(device: saved, persist: false);
      expect(
        management.pairingStateOf('esp32-kitchen-a'),
        QuikotPairingState.paired,
      );
      expect(await management.heartbeat('esp32-kitchen-a'), isNotNull);
    });
  });

  group('Crash / service restart', () {
    test('open orders survive OrderService recreate without reset', () async {
      var service = await bootLocal();
      await service.addOrder(
        tableNumber: 8,
        items: const [OrderItem(name: 'Tea', quantity: 1, unitPrice: 20)],
      );
      final orderId = service.orders.single.orderId;
      service.dispose();

      service = OrderService.local(enablePolling: false, resetOnStart: false);
      addTearDown(service.dispose);
      await service.initialized;
      expect(service.findOrderById(orderId), isNotNull);
      expect(service.statusForTable(8), TableStatus.occupied);
    });
  });
}
