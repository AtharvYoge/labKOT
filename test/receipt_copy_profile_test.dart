import 'package:flutter_test/flutter_test.dart';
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
import 'package:restaurant_pos/services/billing/printer_service.dart';
import 'package:restaurant_pos/services/configuration/configuration_service.dart';
import 'package:restaurant_pos/services/order_service.dart';
import 'package:restaurant_pos/services/printing/adapters/stub_printer_adapters.dart';
import 'package:restaurant_pos/services/printing/print_history_service.dart';
import 'package:restaurant_pos/services/printing/printer_management_service.dart';

import 'support/test_database.dart';

OrderModel _order() {
  return OrderModel(
    orderId: 'ord-copy-1',
    tableNumber: 3,
    items: const [
      OrderItem(name: 'Burger', quantity: 2, unitPrice: 120),
      OrderItem(name: 'Fries', quantity: 1, unitPrice: 80),
    ],
    timestamp: DateTime(2026, 8, 4, 21, 5),
    orderStatus: OrderStatus.newOrder,
  );
}

const _table = RestaurantTable(
  id: 3,
  number: 3,
  seats: 4,
  status: TableStatus.billing,
);

void main() {
  group('ReceiptCopyProfile', () {
    test('json round-trip and catalog defaults', () {
      final catalog = ReceiptCopyProfile.defaultsCatalog();
      expect(catalog, hasLength(3));
      expect(catalog[0].kind, ReceiptCopyKind.customer);
      expect(catalog[0].enabled, isTrue);
      expect(catalog[1].kind, ReceiptCopyKind.merchant);
      expect(catalog[1].enabled, isFalse);
      expect(catalog[2].kind, ReceiptCopyKind.kitchen);
      expect(catalog[2].targetPrinterRole, PrinterRole.kitchen);
      expect(catalog[2].includePrices, isFalse);

      final merchant = ReceiptCopyProfile.merchant().copyWith(enabled: true);
      final restored = ReceiptCopyProfile.fromJson(merchant.toJson());
      expect(restored, merchant);
    });

    test('ReceiptConfiguration embeds and restores copyProfiles', () {
      final original = ReceiptConfiguration.defaults().copyWith(
        showQr: true,
        copyProfiles: [
          ReceiptCopyProfile.customer(),
          ReceiptCopyProfile.merchant().copyWith(enabled: true, copies: 2),
          ReceiptCopyProfile.kitchen().copyWith(enabled: true),
        ],
      );
      final restored = ReceiptConfiguration.fromJson(original.toJson());
      expect(restored, original);
      expect(restored.enabledCopyProfiles, hasLength(3));
    });

    test('applyCopyProfile narrows show* and content flags', () {
      final base = ReceiptConfiguration.defaults().copyWith(showQr: true);
      final kitchen = base.applyCopyProfile(ReceiptCopyProfile.kitchen());
      expect(kitchen.showLogo, isFalse);
      expect(kitchen.showAddress, isFalse);
      expect(kitchen.showGst, isFalse);
      expect(kitchen.showQr, isFalse);
      expect(kitchen.showFooter, isFalse);
      expect(kitchen.includePrices, isFalse);
      expect(kitchen.includePaymentMethod, isFalse);
      expect(kitchen.headerLabel, 'KITCHEN COPY');

      final merchant = base.applyCopyProfile(
        ReceiptCopyProfile.merchant().copyWith(enabled: true),
      );
      expect(merchant.showQr, isFalse);
      expect(merchant.includePrices, isTrue);
      expect(merchant.headerLabel, 'MERCHANT COPY');
    });
  });

  group('ReceiptRuntime copy overlays', () {
    setUpAll(configureTestDatabase);

    setUp(() async {
      await resetTestDatabase();
      RuntimeBootstrap.resetForTesting();
      final boot =
          OrderService.local(enablePolling: false, resetOnStart: true);
      await boot.initialized;
      boot.dispose();
      await ConfigurationService.instance.initialize(isOwner: true);
      RuntimeBootstrap.ensureInitialized();
    });

    test('customer profile header and prices via PrinterService', () {
      final text = PrinterService().buildReceipt(
        table: _table,
        order: _order(),
        paymentMethod: PaymentMethod.cash,
        profile: ReceiptCopyProfile.customer(),
      );
      expect(text, contains('CUSTOMER COPY'));
      expect(text, contains('Subtotal:'));
      expect(text, contains('Payment:'));
    });

    test('kitchen bill copy omits prices and payment QR', () async {
      final service = ConfigurationService.instance;
      await service.updateReceipt(
        service.receipt.copyWith(showQr: true),
      );
      final text = PrinterService().buildReceipt(
        table: _table,
        order: _order(),
        paymentMethod: PaymentMethod.upi,
        profile: ReceiptCopyProfile.kitchen(),
      );
      expect(text, contains('KITCHEN COPY'));
      expect(text, contains('2x Burger'));
      expect(text, isNot(contains('Subtotal:')));
      expect(text, isNot(contains('TOTAL:')));
      expect(text, isNot(contains('Payment:')));
      expect(text, isNot(contains('Pay:')));
      expect(text, isNot(contains('₹')));
    });

    test('merchant profile keeps prices but drops QR', () async {
      final service = ConfigurationService.instance;
      await service.updateReceipt(
        service.receipt.copyWith(showQr: true),
      );
      final text = PrinterService().buildReceipt(
        table: _table,
        order: _order(),
        paymentMethod: PaymentMethod.card,
        profile: ReceiptCopyProfile.merchant().copyWith(enabled: true),
      );
      expect(text, contains('MERCHANT COPY'));
      expect(text, contains('Subtotal:'));
      expect(text, isNot(contains('Pay:')));
    });
  });

  group('PrintHistoryService receipt copies', () {
    late PrinterManagementService management;
    late PrintHistoryService history;

    setUpAll(configureTestDatabase);

    setUp(() async {
      await resetTestDatabase();
      management = PrinterManagementService();
      management.resetForTesting();
      history = PrintHistoryService(management: management);
      history.resetForTesting();
      PrintHistoryService.instance.resetForTesting();

      final boot =
          OrderService.local(enablePolling: false, resetOnStart: true);
      await boot.initialized;
      boot.dispose();
      await ConfigurationService.instance.initialize(isOwner: true);
      RuntimeBootstrap.resetForTesting();
      RuntimeBootstrap.ensureInitialized();
    });

    Future<void> enablePrinters() async {
      final service = ConfigurationService.instance;
      await service.updatePrinters(
        PrinterPreferences.defaults()
            .remember(
              const SavedPrinter(
                id: 'sim-receipt-1',
                displayName: 'Sim Receipt',
                role: PrinterRole.receipt,
              ),
            )
            .remember(
              const SavedPrinter(
                id: 'sim-kitchen-1',
                displayName: 'Sim Kitchen',
                role: PrinterRole.kitchen,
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
      management.ensureAdapterFor(
        const SavedPrinter(
          id: 'sim-kitchen-1',
          displayName: 'Sim Kitchen',
          role: PrinterRole.kitchen,
        ),
      );
    }

    test('deliverReceiptCopies fans out enabled profiles to role printers',
        () async {
      await enablePrinters();
      final service = ConfigurationService.instance;
      await service.updateReceipt(
        service.receipt.copyWith(
          copyProfiles: [
            ReceiptCopyProfile.customer(),
            ReceiptCopyProfile.merchant().copyWith(enabled: true),
            ReceiptCopyProfile.kitchen().copyWith(enabled: true),
          ],
        ),
      );

      final entries = await history.deliverReceiptCopies(
        table: _table,
        order: _order(),
        paymentMethod: PaymentMethod.cash,
      );
      expect(entries, hasLength(3));
      expect(
        entries.map((e) => e.copyKind).toSet(),
        containsAll([
          ReceiptCopyKind.customer,
          ReceiptCopyKind.merchant,
          ReceiptCopyKind.kitchen,
        ]),
      );
      expect(
        entries.singleWhere((e) => e.copyKind == ReceiptCopyKind.customer)
            .printerId,
        'sim-receipt-1',
      );
      expect(
        entries.singleWhere((e) => e.copyKind == ReceiptCopyKind.kitchen)
            .printerId,
        'sim-kitchen-1',
      );
      expect(
        entries.singleWhere((e) => e.copyKind == ReceiptCopyKind.kitchen)
            .textPreview,
        contains('KITCHEN COPY'),
      );

      final receiptAdapter =
          management.adapterFor('sim-receipt-1')! as StubPrinterAdapter;
      final kitchenAdapter =
          management.adapterFor('sim-kitchen-1')! as StubPrinterAdapter;
      expect(receiptAdapter.writeCount, 2);
      expect(kitchenAdapter.writeCount, 1);
    });

    test('single deliverReceipt without profile stays backward compatible',
        () async {
      await enablePrinters();
      final entry = await history.deliverReceipt(
        table: _table,
        order: _order(),
        paymentMethod: PaymentMethod.cash,
      );
      expect(entry.kind, PrintJobKind.receipt);
      expect(entry.copyKind, isNull);
      expect(entry.status, KitchenPrintJobStatus.printed);
      expect(entry.textPreview, contains('RECEIPT'));
    });

    test('reprintReceipt rebuilds with stored copyKind', () async {
      await enablePrinters();
      final printed = await history.deliverReceipt(
        table: _table,
        order: _order(),
        paymentMethod: PaymentMethod.cash,
        profile: ReceiptCopyProfile.merchant().copyWith(enabled: true),
      );
      expect(printed.copyKind, ReceiptCopyKind.merchant);

      final reprinted = await history.reprintReceipt(
        printed.id,
        table: _table,
        order: _order(),
      );
      expect(reprinted.isReprint, isTrue);
      expect(reprinted.copyKind, ReceiptCopyKind.merchant);
      expect(reprinted.textPreview, contains('MERCHANT COPY'));
    });

    test('copies count emits multiple history rows for one profile', () async {
      await enablePrinters();
      final entries = await history.deliverReceiptCopies(
        table: _table,
        order: _order(),
        paymentMethod: PaymentMethod.cash,
        profiles: [
          ReceiptCopyProfile.customer().copyWith(copies: 2),
        ],
      );
      expect(entries, hasLength(2));
      expect(entries.every((e) => e.copyKind == ReceiptCopyKind.customer),
          isTrue);
    });

    test('openCashDrawer pulses once for multiple copies', () async {
      await enablePrinters();
      management.adapters.register(
        StubPrinterAdapter(
          id: 'sim-receipt-1',
          displayName: 'Sim Receipt',
          transport: PrinterTransportKind.simulated,
          supportsCashDrawer: true,
        ),
      );
      final entries = await history.deliverReceiptCopies(
        table: _table,
        order: _order(),
        paymentMethod: PaymentMethod.cash,
        profiles: [
          ReceiptCopyProfile.customer().copyWith(copies: 2),
        ],
        openCashDrawer: true,
      );
      expect(entries, hasLength(2));
      final adapter =
          management.adapterFor('sim-receipt-1')! as StubPrinterAdapter;
      expect(adapter.writeCount, 3);
    });
  });
}
