import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/billing/payment_method.dart';
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/models/order_item.dart';
import 'package:restaurant_pos/models/order_model.dart';
import 'package:restaurant_pos/models/order_status.dart';
import 'package:restaurant_pos/models/printing/kitchen_print_job.dart';
import 'package:restaurant_pos/models/printing/print_document.dart';
import 'package:restaurant_pos/models/printing/print_history_entry.dart';
import 'package:restaurant_pos/models/printing/printer_types.dart';
import 'package:restaurant_pos/models/restaurant_table.dart';
import 'package:restaurant_pos/models/table_status.dart';
import 'package:restaurant_pos/runtime/runtime.dart';
import 'package:restaurant_pos/services/configuration/configuration_service.dart';
import 'package:restaurant_pos/services/order_service.dart';
import 'package:restaurant_pos/services/printing/adapters/stub_printer_adapters.dart';
import 'package:restaurant_pos/services/printing/kitchen_print_document_builder.dart';
import 'package:restaurant_pos/services/printing/kitchen_print_service.dart';
import 'package:restaurant_pos/services/printing/print_history_service.dart';
import 'package:restaurant_pos/services/printing/printer_management_service.dart';

import 'support/test_database.dart';

OrderModel _kotOrder() {
  return OrderModel(
    orderId: 'ord-hist-1',
    tableNumber: 5,
    items: const [
      OrderItem(name: 'Burger', quantity: 1, unitPrice: 120, categoryId: 'mains'),
      OrderItem(name: 'Fries', quantity: 1, unitPrice: 80, categoryId: 'starters'),
    ],
    timestamp: DateTime(2026, 8, 4, 21, 5),
    orderStatus: OrderStatus.newOrder,
  );
}

void main() {
  group('PrintHistoryService', () {
    late PrinterManagementService management;
    late KitchenPrintService kitchen;
    late PrintHistoryService history;

    setUpAll(configureTestDatabase);

    setUp(() async {
      await resetTestDatabase();
      management = PrinterManagementService();
      management.resetForTesting();
      history = PrintHistoryService(management: management);
      history.resetForTesting();
      PrintHistoryService.instance.resetForTesting();
      KitchenPrintService.instance.resetForTesting();

      final boot =
          OrderService.local(enablePolling: false, resetOnStart: true);
      await boot.initialized;
      boot.dispose();
      await ConfigurationService.instance.initialize(isOwner: true);

      kitchen = KitchenPrintService(
        management: management,
        configuration: ConfigurationService.instance,
        history: history,
      );
      kitchen.resetForTesting();
      RuntimeBootstrap.resetForTesting();
      RuntimeBootstrap.ensureInitialized();
    });

    Future<void> enableKitchen() async {
      final service = ConfigurationService.instance;
      await service.updateFeatures(
        service.features.withFlag('kitchenPrinter', true),
      );
      await service.updatePrinters(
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
    }

    test('kitchen prints appear in searchable history', () async {
      await enableKitchen();
      final job = await kitchen.enqueueForOrder(_kotOrder());
      expect(job!.status, KitchenPrintJobStatus.printed);
      expect(history.entries, isNotEmpty);
      expect(history.entries.first.orderId, 'ord-hist-1');
      expect(history.entries.first.kind, PrintJobKind.kot);

      final found = history.search(query: 'burger');
      expect(found, isNotEmpty);
      expect(found.first.orderId, 'ord-hist-1');

      final byTable = history.search(tableNumber: 5, kind: PrintJobKind.kot);
      expect(byTable, hasLength(1));
    });

    test('reprintKot rebuilds via KitchenPrintDocumentBuilder and delivers',
        () async {
      await enableKitchen();
      final job = await kitchen.enqueueForOrder(_kotOrder());
      final adapter =
          management.adapterFor('sim-kitchen-1')! as StubPrinterAdapter;
      final writesAfterFirst = adapter.writeCount;

      final reprinted = await history.reprintKot(job!.id);
      expect(reprinted.isReprint, isTrue);
      expect(reprinted.reprintedFromId, job.id);
      expect(reprinted.status, KitchenPrintJobStatus.printed);
      expect(adapter.writeCount, writesAfterFirst + 1);

      final expected = const KitchenPrintDocumentBuilder().buildText(
        _kotOrder().copyWith(items: job.itemsSnapshot ?? _kotOrder().items),
      );
      // Snapshot lines still present after reprint.
      expect(reprinted.textPreview, contains('1x Burger'));
      expect(expected, contains('1x Burger'));
    });

    test('void history reprint keeps VOID header', () async {
      await enableKitchen();
      final jobs = await kitchen.enqueueVoidJobsForOrder(
        _kotOrder(),
        reason: 'allergy',
      );
      expect(jobs.single.ticketKind, KitchenTicketKind.voidTicket);
      final reprinted = await history.reprintKot(jobs.single.id);
      expect(reprinted.ticketKind, KitchenTicketKind.voidTicket);
      expect(reprinted.textPreview, contains('VOID'));
      expect(reprinted.textPreview, contains('VOID: allergy'));
      expect(history.search(query: 'void'), isNotEmpty);
    });

    test('deliverReceipt records history without alternate formatter', () async {
      final service = ConfigurationService.instance;
      await service.updatePrinters(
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
        id: 5,
        number: 5,
        seats: 4,
        status: TableStatus.occupied,
      );
      final order = _kotOrder();
      final entry = await history.deliverReceipt(
        table: table,
        order: order,
        paymentMethod: PaymentMethod.cash,
      );
      expect(entry.kind, PrintJobKind.receipt);
      expect(entry.source, PrintHistorySource.receipt);
      expect(entry.status, KitchenPrintJobStatus.printed);
      expect(entry.paymentMethod, PaymentMethod.cash);
      expect(history.search(kind: PrintJobKind.receipt), hasLength(1));

      final adapter =
          management.adapterFor('sim-receipt-1')! as StubPrinterAdapter;
      final writes = adapter.writeCount;
      final reprinted = await history.reprintReceipt(
        entry.id,
        table: table,
        order: order,
        paymentMethod: PaymentMethod.cash,
      );
      expect(reprinted.isReprint, isTrue);
      expect(adapter.writeCount, writes + 1);
    });

    test('deliverReceiptCopies optionally pulses cash drawer once', () async {
      final service = ConfigurationService.instance;
      await service.updatePrinters(
        PrinterPreferences.defaults().remember(
          const SavedPrinter(
            id: 'sim-receipt-1',
            displayName: 'Sim Receipt',
            role: PrinterRole.receipt,
          ),
        ),
      );
      management.adapters.register(
        StubPrinterAdapter(
          id: 'sim-receipt-1',
          displayName: 'Sim Receipt',
          transport: PrinterTransportKind.simulated,
          supportsCashDrawer: true,
        ),
      );

      const table = RestaurantTable(
        id: 5,
        number: 5,
        seats: 4,
        status: TableStatus.occupied,
      );
      final order = _kotOrder();
      final entries = await history.deliverReceiptCopies(
        table: table,
        order: order,
        paymentMethod: PaymentMethod.cash,
        openCashDrawer: true,
      );
      expect(entries, isNotEmpty);
      expect(entries.first.status, KitchenPrintJobStatus.printed);

      final adapter =
          management.adapterFor('sim-receipt-1')! as StubPrinterAdapter;
      // One receipt write + one ESC p drawer pulse.
      expect(adapter.writeCount, 2);
      expect(adapter.lastWrittenBytes.take(5), [0x1B, 0x40, 0x1B, 0x70, 0x00]);

      final writesAfterDrawer = adapter.writeCount;
      final withoutDrawer = await history.deliverReceiptCopies(
        table: table,
        order: order,
        paymentMethod: PaymentMethod.card,
        openCashDrawer: false,
      );
      expect(withoutDrawer, isNotEmpty);
      expect(adapter.writeCount, writesAfterDrawer + 1);
    });

    test('cash drawer no-op when adapter has no capability', () async {
      final service = ConfigurationService.instance;
      await service.updatePrinters(
        PrinterPreferences.defaults().remember(
          const SavedPrinter(
            id: 'sim-receipt-1',
            displayName: 'Sim Receipt',
            role: PrinterRole.receipt,
          ),
        ),
      );
      management.adapters.register(
        StubPrinterAdapter(
          id: 'sim-receipt-1',
          displayName: 'Sim Receipt',
          transport: PrinterTransportKind.simulated,
          supportsCashDrawer: false,
        ),
      );

      const table = RestaurantTable(
        id: 5,
        number: 5,
        seats: 4,
        status: TableStatus.occupied,
      );
      await history.deliverReceiptCopies(
        table: table,
        order: _kotOrder(),
        paymentMethod: PaymentMethod.cash,
        openCashDrawer: true,
      );
      final adapter =
          management.adapterFor('sim-receipt-1')! as StubPrinterAdapter;
      expect(adapter.capabilities.supportsCashDrawer, isFalse);
      expect(adapter.writeCount, 1);
    });

    test('test print is recorded in history', () async {
      management.ensureAdapter(
        id: 'sim-receipt-1',
        displayName: 'Sim Receipt',
        transport: PrinterTransportKind.simulated,
      );
      // Use history-aware management instance.
      final mgmt = PrinterManagementService(history: history);
      mgmt.ensureAdapter(
        id: 'sim-receipt-1',
        displayName: 'Sim Receipt',
        transport: PrinterTransportKind.simulated,
      );
      await mgmt.testPrintAndDeliver(
        printerId: 'sim-receipt-1',
        displayName: 'Sim Receipt',
        transport: PrinterTransportKind.simulated,
      );
      expect(history.search(source: PrintHistorySource.test), hasLength(1));
    });
  });
}
