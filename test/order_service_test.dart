import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/billing/payment_method.dart';
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/models/order_item.dart';
import 'package:restaurant_pos/models/order_status.dart';
import 'package:restaurant_pos/models/printing/kitchen_print_job.dart';
import 'package:restaurant_pos/models/printing/print_document.dart';
import 'package:restaurant_pos/models/printing/printer_types.dart';
import 'package:restaurant_pos/models/table_status.dart';
import 'package:restaurant_pos/services/configuration/configuration_service.dart';
import 'package:restaurant_pos/services/hardware/quikot_event_sync_service.dart';
import 'package:restaurant_pos/services/order_service.dart';
import 'package:restaurant_pos/services/printing/adapters/stub_printer_adapters.dart';
import 'package:restaurant_pos/services/printing/kitchen_print_service.dart';
import 'package:restaurant_pos/services/printing/print_history_service.dart';
import 'package:restaurant_pos/services/printing/printer_management_service.dart';

import 'support/test_database.dart';

void main() {
  setUpAll(configureTestDatabase);

  setUp(() async {
    await resetTestDatabase();
  });

  test('addOrder stores order and notifies listeners', () async {
    final service = OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;
    var notified = false;
    service.addListener(() => notified = true);

    await service.addOrder(
      tableNumber: 2,
      items: const [
        OrderItem(name: 'Pizza', quantity: 1, unitPrice: 12.99),
      ],
      notes: 'Extra cheese',
    );

    expect(service.orders.length, 1);
    expect(service.statusForTable(2), TableStatus.occupied);
    expect(notified, isTrue);
    service.dispose();
  });

  test('kitchen status updates sync table through ready', () async {
    final service = OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;
    await service.addOrder(
      tableNumber: 1,
      items: const [OrderItem(name: 'Pizza', quantity: 1, unitPrice: 10)],
    );

    final orderId = service.orders.first.orderId;
    await service.updateKitchenStatus(orderId, OrderStatus.preparing);
    expect(service.statusForTable(1), TableStatus.preparing);

    await service.updateKitchenStatus(orderId, OrderStatus.ready);
    expect(service.statusForTable(1), TableStatus.ready);
    expect(service.kitchenOrders.length, 1);
    expect(service.orders.first.readyAt, isNotNull);
    service.dispose();
  });

  test('full table lifecycle to available', () async {
    final service = OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;
    await service.addOrder(
      tableNumber: 5,
      items: const [OrderItem(name: 'Tea', quantity: 1, unitPrice: 3)],
    );

    final orderId = service.orders.first.orderId;
    await service.updateKitchenStatus(orderId, OrderStatus.ready);
    await service.markFoodDelivered(5);
    expect(service.statusForTable(5), TableStatus.dining);
    expect(service.kitchenOrders, isEmpty);
    expect(service.activeOrderForTable(5)?.diningStartedAt, isNotNull);

    await service.markBillRequested(5);
    expect(service.statusForTable(5), TableStatus.billing);
    expect(service.activeOrderForTable(5)?.billRequestedAt, isNotNull);

    await service.completePayment(5);
    expect(service.statusForTable(5), TableStatus.available);
    expect(service.orders, isEmpty);
    service.dispose();
  });

  test('dining and billing states are not overwritten by order sync', () async {
    final service = OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;
    await service.addOrder(
      tableNumber: 3,
      items: const [OrderItem(name: 'Soup', quantity: 1, unitPrice: 5)],
    );
    final orderId = service.orders.first.orderId;
    await service.updateKitchenStatus(orderId, OrderStatus.ready);
    await service.markFoodDelivered(3);

    await service.updateKitchenStatus(orderId, OrderStatus.preparing);
    expect(service.statusForTable(3), TableStatus.dining);
    service.dispose();
  });

  test('completePayment only works from billing', () async {
    final service = OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;
    await service.addOrder(
      tableNumber: 4,
      items: const [OrderItem(name: 'A', quantity: 1, unitPrice: 1)],
    );
    await service.completePayment(4);
    expect(service.statusForTable(4), TableStatus.occupied);
    service.dispose();
  });

  test('ready status creates waiter notification', () async {
    final service = OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;
    await service.addOrder(
      tableNumber: 9,
      items: const [OrderItem(name: 'Coffee', quantity: 1, unitPrice: 4)],
    );
    final orderId = service.orders.first.orderId;

    await service.updateKitchenStatus(orderId, OrderStatus.ready);
    final notifications = service.consumeWaiterNotifications();

    expect(notifications.length, 1);
    expect(notifications.first.message, contains('Table 9'));
    expect(service.consumeWaiterNotifications(), isEmpty);
    service.dispose();
  });

  Future<void> _enableKitchenPrintForTest() async {
    await ConfigurationService.instance.initialize(isOwner: true);
    final config = ConfigurationService.instance;
    await config.updateFeatures(
      config.features.withFlag('kitchenPrinter', true),
    );
    await config.updatePrinters(
      PrinterPreferences.defaults().remember(
        const SavedPrinter(
          id: 'sim-kitchen-1',
          displayName: 'Kitchen',
          role: PrinterRole.kitchen,
        ),
      ),
    );
    PrinterManagementService.instance.resetForTesting();
    PrinterManagementService.instance.ensureAdapterFor(
      const SavedPrinter(
        id: 'sim-kitchen-1',
        displayName: 'Kitchen',
        role: PrinterRole.kitchen,
      ),
    );
    KitchenPrintService.instance.resetForTesting();
  }

  test('cancelOrder removes order and prints CANCEL when kitchen enabled',
      () async {
    final service = OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;
    await _enableKitchenPrintForTest();
    QuikotEventSyncService.instance.resetForTesting();

    await service.addOrder(
      tableNumber: 6,
      items: const [OrderItem(name: 'Pasta', quantity: 1, unitPrice: 10)],
    );
    final orderId = service.orders.first.orderId;

    await service.cancelOrder(orderId: orderId, reason: 'wrong ticket');
    expect(service.findOrderById(orderId), isNull);
    expect(service.statusForTable(6), TableStatus.available);

    final cancelJobs = KitchenPrintService.instance.jobs
        .where((j) => j.ticketKind == KitchenTicketKind.cancelTicket)
        .toList();
    expect(cancelJobs, isNotEmpty);
    expect(cancelJobs.first.textPreview, contains('CANCEL'));
    service.dispose();
  });

  test('voidOrder full void removes order and prints VOID', () async {
    final service = OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;
    await _enableKitchenPrintForTest();

    await service.addOrder(
      tableNumber: 7,
      items: const [
        OrderItem(name: 'Burger', quantity: 1, unitPrice: 12),
        OrderItem(name: 'Fries', quantity: 1, unitPrice: 5),
      ],
    );
    final orderId = service.orders.first.orderId;
    await service.voidOrder(orderId: orderId, reason: 'comp');
    expect(service.findOrderById(orderId), isNull);

    final voidJobs = KitchenPrintService.instance.jobs
        .where((j) => j.ticketKind == KitchenTicketKind.voidTicket)
        .toList();
    expect(voidJobs, isNotEmpty);
    expect(voidJobs.first.textPreview, contains('VOID'));
    service.dispose();
  });

  test('voidOrder partial keeps remaining items', () async {
    final service = OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;
    await _enableKitchenPrintForTest();

    const burger = OrderItem(name: 'Burger', quantity: 1, unitPrice: 12);
    const fries = OrderItem(name: 'Fries', quantity: 1, unitPrice: 5);
    await service.addOrder(tableNumber: 8, items: const [burger, fries]);
    final orderId = service.orders.first.orderId;

    await service.voidOrder(orderId: orderId, items: const [burger]);
    final remaining = service.findOrderById(orderId);
    expect(remaining, isNotNull);
    expect(remaining!.items, hasLength(1));
    expect(remaining.items.single.name, 'Fries');
    service.dispose();
  });

  Future<void> _enableReceiptPrintForTest() async {
    await ConfigurationService.instance.initialize(isOwner: true);
    final config = ConfigurationService.instance;
    await config.updatePrinters(
      PrinterPreferences.defaults().remember(
        const SavedPrinter(
          id: 'sim-receipt-1',
          displayName: 'Receipt',
          role: PrinterRole.receipt,
        ),
      ),
    );
    PrinterManagementService.instance.resetForTesting();
    PrinterManagementService.instance.ensureAdapterFor(
      const SavedPrinter(
        id: 'sim-receipt-1',
        displayName: 'Receipt',
        role: PrinterRole.receipt,
      ),
    );
    PrintHistoryService.instance.resetForTesting();
  }

  test('completePayment delivers receipt through print history', () async {
    final service = OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;
    await _enableReceiptPrintForTest();

    await service.addOrder(
      tableNumber: 5,
      items: const [OrderItem(name: 'Tea', quantity: 1, unitPrice: 3)],
    );
    final orderId = service.orders.first.orderId;
    await service.updateKitchenStatus(orderId, OrderStatus.ready);
    await service.markFoodDelivered(5);
    await service.markBillRequested(5);

    await service.completePayment(5, paymentMethod: 'cash');
    expect(service.statusForTable(5), TableStatus.available);

    final receipts = PrintHistoryService.instance.search(
      kind: PrintJobKind.receipt,
    );
    expect(receipts, isNotEmpty);
    expect(receipts.first.status, KitchenPrintJobStatus.printed);
    expect(receipts.first.paymentMethod, PaymentMethod.cash);
    expect(receipts.first.textPreview, contains('Tea'));

    final adapter = PrinterManagementService.instance
        .adapterFor('sim-receipt-1')! as StubPrinterAdapter;
    // Receipt write + automatic cash-drawer pulse on cash tender.
    expect(adapter.writeCount, 2);
    service.dispose();
  });
}
