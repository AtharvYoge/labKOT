import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/models/hardware/quikot_device_types.dart';
import 'package:restaurant_pos/models/hardware/quikot_protocol.dart';
import 'package:restaurant_pos/models/order_item.dart';
import 'package:restaurant_pos/models/order_status.dart';
import 'package:restaurant_pos/models/printing/kitchen_print_job.dart';
import 'package:restaurant_pos/models/printing/print_document.dart';
import 'package:restaurant_pos/models/printing/printer_types.dart';
import 'package:restaurant_pos/models/table_status.dart';
import 'package:restaurant_pos/runtime/runtime_bootstrap.dart';
import 'package:restaurant_pos/runtime/runtime_engine.dart';
import 'package:restaurant_pos/services/configuration/configuration_service.dart';
import 'package:restaurant_pos/services/hardware/adapters/quikot_device_adapter.dart';
import 'package:restaurant_pos/services/hardware/adapters/simulated_esp32_adapter.dart';
import 'package:restaurant_pos/services/hardware/quikot_device_management_service.dart';
import 'package:restaurant_pos/services/hardware/quikot_event_sync_service.dart';
import 'package:restaurant_pos/services/order_service.dart';
import 'package:restaurant_pos/services/printing/adapters/stub_printer_adapters.dart';
import 'package:restaurant_pos/services/printing/kitchen_print_service.dart';
import 'package:restaurant_pos/services/printing/print_history_service.dart';
import 'package:restaurant_pos/services/printing/printer_management_service.dart';
import 'package:restaurant_pos/studio/component_registry.dart';

import 'support/test_database.dart';

/// Step 7.7 — hardware / print / workflow acceptance (stub transports only).
void main() {
  group('Step 7.7 hardware acceptance', () {
    late PrinterManagementService printers;
    late KitchenPrintService kitchenPrint;
    late QuikotDeviceManagementService quikot;
    late QuikotEventSyncService sync;
    late OrderService orders;

    setUpAll(configureTestDatabase);

    setUp(() async {
      await resetTestDatabase();
      resetHardwareSingletonsForTesting();
      RuntimeBootstrap.resetForTesting();

      printers = PrinterManagementService();
      printers.resetForTesting();
      kitchenPrint = KitchenPrintService(
        management: printers,
        configuration: ConfigurationService.instance,
      );
      kitchenPrint.resetForTesting();
      KitchenPrintService.instance.resetForTesting();

      quikot = QuikotDeviceManagementService(
        configuration: ConfigurationService.instance,
      );
      quikot.resetForTesting();
      QuikotDeviceManagementService.instance.resetForTesting();

      sync = QuikotEventSyncService(
        devices: quikot,
        configuration: ConfigurationService.instance,
        kitchenPrint: kitchenPrint,
      );
      sync.resetForTesting();
      QuikotEventSyncService.instance.resetForTesting();

      orders = OrderService.local(enablePolling: false, resetOnStart: true);
      await orders.initialized;
      await ConfigurationService.instance.initialize(isOwner: true);
    });

    tearDown(() {
      orders.dispose();
    });

    Future<void> enablePrintAndHardware() async {
      final cfg = ConfigurationService.instance;
      await cfg.updateFeatures(
        cfg.features
            .withFlag('kitchenPrinter', true)
            .withFlag('quikotHardware', true),
      );
      await cfg.updatePrinters(
        PrinterPreferences.defaults()
            .remember(
              const SavedPrinter(
                id: 'sim-receipt-1',
                displayName: 'Receipt Printer',
                role: PrinterRole.receipt,
              ),
            )
            .remember(
              const SavedPrinter(
                id: 'sim-kitchen-1',
                displayName: 'Kitchen Printer',
                role: PrinterRole.kitchen,
              ),
            ),
      );
      printers.ensureAdapterFor(
        const SavedPrinter(
          id: 'sim-receipt-1',
          displayName: 'Receipt Printer',
          role: PrinterRole.receipt,
        ),
      );
      printers.ensureAdapterFor(
        const SavedPrinter(
          id: 'sim-kitchen-1',
          displayName: 'Kitchen Printer',
          role: PrinterRole.kitchen,
        ),
      );

      await quikot.discover();
      await quikot.pairDevice(
        device: const SavedQuikotDevice(
          id: 'esp32-kitchen-a',
          displayName: 'QuiKOT Kitchen A',
          role: QuikotDeviceRole.kitchenBump,
        ),
      );
      await quikot.pairDevice(
        device: const SavedQuikotDevice(
          id: 'esp32-table-4',
          displayName: 'QuiKOT Table 4',
          role: QuikotDeviceRole.waiterCall,
          tableNumber: 4,
        ),
      );

      // Wire singletons OrderService hooks use.
      QuikotDeviceManagementService.instance.resetForTesting();
      for (final saved in ConfigurationService.instance.quikot.devices) {
        QuikotDeviceManagementService.instance.ensureAdapterFor(saved);
        await QuikotDeviceManagementService.instance.pairDevice(
          device: saved,
          persist: false,
        );
      }
      PrinterManagementService.instance.resetForTesting();
      for (final saved in ConfigurationService.instance.printers.printers) {
        PrinterManagementService.instance.ensureAdapterFor(saved);
      }
    }

    test('pairing, unpair, and re-pair persist preferences', () async {
      await enablePrintAndHardware();
      expect(
        quikot.pairingStateOf('esp32-kitchen-a'),
        QuikotPairingState.paired,
      );
      expect(
        ConfigurationService.instance.quikot.deviceById('esp32-kitchen-a'),
        isNotNull,
      );

      await quikot.unpairDevice('esp32-kitchen-a');
      expect(
        quikot.pairingStateOf('esp32-kitchen-a'),
        QuikotPairingState.unpaired,
      );
      expect(
        ConfigurationService.instance.quikot.deviceById('esp32-kitchen-a'),
        isNull,
      );

      final repaired = await quikot.pairDevice(
        device: const SavedQuikotDevice(
          id: 'esp32-kitchen-a',
          displayName: 'QuiKOT Kitchen A',
          role: QuikotDeviceRole.kitchenBump,
        ),
      );
      expect(repaired.pairingToken, isNotEmpty);
      expect(
        quikot.pairingStateOf('esp32-kitchen-a'),
        QuikotPairingState.paired,
      );
    });

    test('heartbeat, heartbeatAll, and stale detection', () async {
      await enablePrintAndHardware();
      await quikot.connect('esp32-kitchen-a');
      await quikot.connect('esp32-table-4');

      final single = await quikot.heartbeat('esp32-kitchen-a');
      expect(single, isNotNull);
      expect(single!.isStale(), isFalse);

      final all = await quikot.heartbeatAll();
      expect(all.keys, containsAll(['esp32-kitchen-a', 'esp32-table-4']));

      final stale = QuikotHeartbeat(
        deviceId: 'esp32-kitchen-a',
        receivedAt: DateTime.now().subtract(const Duration(seconds: 45)),
      );
      expect(stale.isStale(), isTrue);
      expect(
        quikot.connectionStateOf('esp32-kitchen-a')!.isConnected,
        isTrue,
      );
    });

    test('reconnect after disconnect restores delivery', () async {
      await enablePrintAndHardware();
      await quikot.connect('esp32-kitchen-a');
      await quikot.disconnect('esp32-kitchen-a');
      expect(
        quikot.connectionStateOf('esp32-kitchen-a'),
        QuikotConnectionState.disconnected,
      );

      final adapter =
          quikot.adapterFor('esp32-kitchen-a')! as StubQuikotDeviceAdapter;
      adapter.setOnlineForTesting(false);
      await expectLater(quikot.connect('esp32-kitchen-a'), throwsStateError);

      adapter.setOnlineForTesting(true);
      await quikot.connect('esp32-kitchen-a');
      final result = await quikot.deliver(
        message: QuikotProtocolMessage.command(
          deviceId: 'esp32-kitchen-a',
          action: QuikotCommandAction.clearAlert,
        ),
      );
      expect(result.accepted, isTrue);
    });

    test('QuiKOT deliverWithRetry recovers after stub rejection', () async {
      await enablePrintAndHardware();
      final adapter =
          quikot.adapterFor('esp32-kitchen-a')! as StubQuikotDeviceAdapter;
      await quikot.connect('esp32-kitchen-a');
      adapter.failNextSend();

      final result = await quikot.deliverWithRetry(
        message: QuikotProtocolMessage.command(
          deviceId: 'esp32-kitchen-a',
          action: QuikotCommandAction.ticketAlert,
          payload: {'orderId': 'ord-retry'},
        ),
        maxAttempts: 3,
      );
      expect(result.accepted, isTrue);
      expect(adapter.sendCount, 1);
    });

    test('printer reconnect + kitchen print retryAllFailed', () async {
      await enablePrintAndHardware();
      final adapter =
          printers.adapterFor('sim-kitchen-1')! as StubPrinterAdapter;
      adapter.failNextWrite();
      final orderItems = const [
        OrderItem(name: 'Soup', quantity: 1, unitPrice: 90),
      ];
      // Build a synthetic order via OrderService then print with local kitchen.
      await orders.addOrder(tableNumber: 1, items: orderItems);
      final order = orders.orders.first;

      // Direct kitchen service with injected management (not singleton).
      final job = await kitchenPrint.enqueueForOrder(order, maxAttempts: 1);
      expect(job!.status, KitchenPrintJobStatus.failed);

      await kitchenPrint.retryAllFailed(orderFor: (_) => order);
      expect(kitchenPrint.failedJobs, isEmpty);
      expect(
        kitchenPrint.jobs.any((j) => j.status == KitchenPrintJobStatus.printed),
        isTrue,
      );

      // Printer reconnect path
      await printers.connect('sim-receipt-1');
      await printers.disconnect('sim-receipt-1');
      await printers.connect('sim-receipt-1');
      final delivered = await printers.deliverEscPos(
        printerId: 'sim-receipt-1',
        bytes: const [0x1B, 0x40],
      );
      expect(delivered.accepted, isTrue);
    });

    test('state sync + simulateButtonPress → workflow mapping', () async {
      await enablePrintAndHardware();
      final stateRecord = await sync.syncKitchenState(
        activeTicketCount: 2,
        reason: 'acceptance',
      );
      expect(stateRecord, isNotNull);
      expect(stateRecord!.action, 'state_sync');

      final event = await quikot.simulateButtonPress(
        deviceId: 'esp32-table-4',
        action: QuikotEventAction.callWaiter,
        payload: {'tableNumber': 4},
      );
      final handled = await sync.handleDeviceEvent(event);
      expect(handled!.workflowComponentId, 'workflow.notify');
      expect(sync.runtimeExtra()['enabled'], isTrue);
      expect(sync.runtimeExtra()['pairedCount'], greaterThan(0));
    });

    test('printer + QuiKOT coexistence and OrderService local hooks', () async {
      await enablePrintAndHardware();

      // Singleton kitchen print shares PrinterManagementService.instance.
      KitchenPrintService.instance.resetForTesting();

      await orders.addOrder(
        tableNumber: 4,
        items: const [
          OrderItem(name: 'Burger', quantity: 2, unitPrice: 120),
        ],
        notes: 'no onions',
      );

      // Local authority now enqueues KOT when kitchenPrinter is on.
      final kotJobs = KitchenPrintService.instance.jobs;
      expect(kotJobs, isNotEmpty);
      expect(kotJobs.first.status, KitchenPrintJobStatus.printed);
      expect(kotJobs.first.textPreview, contains('Burger'));

      // QuiKOT kitchen alert from OrderService → sync singleton path.
      final syncJobs = QuikotEventSyncService.instance.records;
      expect(
        syncJobs.any((r) => r.action == QuikotCommandAction.ticketAlert),
        isTrue,
      );

      final orderId = orders.orders.first.orderId;
      await orders.updateKitchenStatus(orderId, OrderStatus.preparing);
      await orders.updateKitchenStatus(orderId, OrderStatus.ready);
      await orders.markFoodDelivered(4);
      expect(orders.statusForTable(4), TableStatus.dining);

      await orders.markBillRequested(4);
      expect(orders.statusForTable(4), TableStatus.billing);

      await orders.completePayment(4, paymentMethod: 'upi');
      expect(orders.statusForTable(4), TableStatus.available);
      final receipts = PrintHistoryService.instance.search(
        kind: PrintJobKind.receipt,
      );
      expect(receipts, isNotEmpty);
      expect(receipts.first.status, KitchenPrintJobStatus.printed);
      expect(receipts.first.paymentMethod?.name, 'upi');
      final receiptAdapter = PrinterManagementService.instance
          .adapterFor('sim-receipt-1')! as StubPrinterAdapter;
      expect(receiptAdapter.writeCount, greaterThan(0));

      // Receipt + kitchen adapters still coexist in prefs.
      final prefs = ConfigurationService.instance.printers;
      expect(prefs.defaultReceiptPrinterId, 'sim-receipt-1');
      expect(prefs.defaultKitchenPrinterId, 'sim-kitchen-1');
      expect(
        PrinterManagementService.instance.adapterFor('sim-receipt-1'),
        isNotNull,
      );
      expect(
        PrinterManagementService.instance.adapterFor('sim-kitchen-1'),
        isNotNull,
      );
    });

    test('workflow resolve includes QuiKOT hardware nodes', () {
      expect(ComponentRegistry.find('workflow.quikotBump'), isNotNull);
      final config = WorkflowConfiguration(
        nodes: const [
          WorkflowNode(id: 'n1', componentId: 'workflow.start'),
          WorkflowNode(id: 'n2', componentId: 'workflow.quikotBump'),
          WorkflowNode(id: 'n3', componentId: 'workflow.quikotAlert'),
          WorkflowNode(id: 'n4', componentId: 'workflow.notify'),
          WorkflowNode(id: 'n5', componentId: 'workflow.end'),
        ],
        edges: const [
          WorkflowEdge(id: 'e1', fromNodeId: 'n1', toNodeId: 'n2'),
          WorkflowEdge(id: 'e2', fromNodeId: 'n2', toNodeId: 'n3'),
          WorkflowEdge(id: 'e3', fromNodeId: 'n3', toNodeId: 'n4'),
          WorkflowEdge(id: 'e4', fromNodeId: 'n4', toNodeId: 'n5'),
        ],
      );
      final graph = RuntimeEngine.instance.workflow.resolve(config);
      expect(graph.nodes.length, 5);
      expect(
        graph.nodes.values.map((n) => n.componentId),
        containsAll([
          'workflow.quikotBump',
          'workflow.quikotAlert',
          'workflow.notify',
        ]),
      );
    });

    test('role-based kitchen alert fallback without prefs string matching',
        () async {
      await ConfigurationService.instance.updateFeatures(
        ConfigurationService.instance.features
            .withFlag('quikotHardware', true),
      );
      await quikot.discover();
      // No paired prefs — uses discovered suggestedRole == kitchenBump.
      final results = await quikot.alertKitchenTicket(
        orderId: 'ord-fallback',
        tableNumber: 9,
      );
      expect(results, isNotEmpty);
      expect(results.every((r) => r.accepted), isTrue);
      final adapter =
          quikot.adapterFor('esp32-kitchen-a')! as StubQuikotDeviceAdapter;
      expect(adapter.lastLedState['orderId'], 'ord-fallback');
    });

    test('PrintJobKind.kot and receipt adapters remain distinct', () async {
      await enablePrintAndHardware();
      await orders.addOrder(
        tableNumber: 2,
        items: const [OrderItem(name: 'Tea', quantity: 1, unitPrice: 3)],
      );
      final order = orders.orders.first;
      final kot = await kitchenPrint.enqueueForOrder(order);
      expect(kot?.byteCount ?? 0, greaterThan(0));

      final receiptTest = printers.testPrint(
        printerId: 'sim-receipt-1',
        displayName: 'Receipt Printer',
        jobKind: PrintJobKind.receipt,
      );
      expect(receiptTest.jobKind, PrintJobKind.receipt);
      final kotTest = printers.testPrint(
        printerId: 'sim-kitchen-1',
        displayName: 'Kitchen Printer',
        jobKind: PrintJobKind.kot,
      );
      expect(kotTest.jobKind, PrintJobKind.kot);
    });
  });
}
