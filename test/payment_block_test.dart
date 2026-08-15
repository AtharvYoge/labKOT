import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/billing/payment_method.dart';
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/models/configuration/configuration_snapshot.dart';
import 'package:restaurant_pos/models/order_item.dart';
import 'package:restaurant_pos/models/order_model.dart';
import 'package:restaurant_pos/models/order_status.dart';
import 'package:restaurant_pos/models/printing/print_document.dart';
import 'package:restaurant_pos/models/restaurant_table.dart';
import 'package:restaurant_pos/models/table_status.dart';
import 'package:restaurant_pos/runtime/runtime.dart';
import 'package:restaurant_pos/services/printing/esc_pos_encoder.dart';
import 'package:restaurant_pos/services/printing/esc_pos_qr.dart';
import 'package:restaurant_pos/services/printing/print_document_builder.dart';
import 'package:restaurant_pos/services/printing/adapters/printer_adapter.dart';
import 'package:restaurant_pos/studio/component_registry.dart';
import 'package:restaurant_pos/studio/receipt_canvas_controller.dart';
import 'package:restaurant_pos/utils/payment_uri_builder.dart';

import 'package:flutter/material.dart';

void main() {
  group('PaymentUriBuilder', () {
    test('builds upi://pay from restaurant VPA fields', () {
      final restaurant = RestaurantConfiguration.defaults().copyWith(
        upiPa: 'shop@upi',
        upiPn: 'LabKOT Cafe',
      );
      final uri = PaymentUriBuilder.build(
        restaurant: restaurant,
        config: const PaymentQrConfig(includeAmount: true, currencyCode: 'INR'),
        amount: 252.5,
        transactionNote: 'ord-1',
      );
      expect(uri, startsWith('upi://pay?'));
      expect(uri, contains('pa=shop%40upi'));
      expect(uri, contains('pn=LabKOT'));
      expect(uri, contains('am=252.50'));
      expect(uri, contains('cu=INR'));
      expect(uri, contains('tn=ord-1'));
    });

    test('paymentUri override wins over assembled UPI', () {
      final restaurant = RestaurantConfiguration.defaults().copyWith(
        upiPa: 'shop@upi',
        paymentUri: 'https://pay.example/r/abc',
      );
      expect(
        PaymentUriBuilder.build(restaurant: restaurant),
        'https://pay.example/r/abc',
      );
    });

    test('returns null when no payment identity', () {
      expect(
        PaymentUriBuilder.build(
          restaurant: RestaurantConfiguration.defaults(),
        ),
        isNull,
      );
    });
  });

  group('Payment Block — ReceiptRuntime + print', () {
    test('buildText emits Pay URI when showQr and VPA configured', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      final snapshot = ConfigurationSnapshot.defaults().copyWith(
        restaurant: RestaurantConfiguration.defaults().copyWith(
          upiPa: 'merchant@okaxis',
          upiPn: 'LabKOT',
        ),
        receipt: ReceiptConfiguration.defaults().copyWith(
          showQr: true,
          sections: [
            ...ReceiptConfiguration.defaults().sections,
            'qr',
          ],
          paymentQr: const PaymentQrConfig(includeAmount: true),
        ),
      );
      final text = engine.receipt.buildText(
        RenderContext(
          snapshot: snapshot,
          screenSize: const Size(80, 80),
          platform: TargetPlatform.android,
        ),
        snapshot.receipt,
        table: const RestaurantTable(
          id: 1,
          number: 1,
          seats: 2,
          status: TableStatus.billing,
        ),
        order: OrderModel(
          orderId: 'ord-pay-1',
          tableNumber: 1,
          items: const [
            OrderItem(name: 'Tea', quantity: 1, unitPrice: 40),
          ],
          timestamp: DateTime(2026, 8, 4, 12),
          orderStatus: OrderStatus.ready,
        ),
        paymentMethod: PaymentMethod.upi,
        gstRate: 0.05,
      );
      expect(text, contains('Scan to pay'));
      expect(text, contains('Pay: upi://pay?'));
      expect(text, contains('pa=merchant%40okaxis'));
      expect(text, contains('am='));
      expect(text, contains('tn=ord-pay-1'));
    });

    test('buildText asset mode emits QR image marker', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      final snapshot = ConfigurationSnapshot.defaults().copyWith(
        restaurant: RestaurantConfiguration.defaults().copyWith(
          paymentQrBase64: 'placeholder-qr',
        ),
        receipt: ReceiptConfiguration.defaults().copyWith(
          showQr: true,
          sections: ['header', 'items', 'qr', 'footer'],
          paymentQr: const PaymentQrConfig(mode: PaymentQrMode.asset),
        ),
      );
      final text = engine.receipt.buildText(
        RenderContext(
          snapshot: snapshot,
          screenSize: const Size(80, 80),
          platform: TargetPlatform.android,
        ),
        snapshot.receipt,
        table: const RestaurantTable(
          id: 1,
          number: 1,
          seats: 2,
          status: TableStatus.billing,
        ),
        order: OrderModel(
          orderId: 'ord-asset',
          tableNumber: 1,
          items: const [
            OrderItem(name: 'Soup', quantity: 1, unitPrice: 100),
          ],
          timestamp: DateTime(2026, 8, 4, 12),
          orderStatus: OrderStatus.ready,
        ),
        paymentMethod: PaymentMethod.cash,
        gstRate: 0.05,
      );
      expect(text, contains('Pay: [QR image]'));
    });

    test('Pay URI line becomes PrintQrPlaceholder and ESC/POS QR commands', () {
      const text = 'Scan to pay\nPay: upi://pay?pa=a%40b&am=10.00\n';
      final doc = const PrintDocumentBuilder().fromReceiptText(text);
      expect(doc.blocks.whereType<PrintQrPlaceholder>(), hasLength(1));
      expect(
        doc.blocks.whereType<PrintQrPlaceholder>().single.payload,
        'upi://pay?pa=a%40b&am=10.00',
      );
      final encoder = EscPosEncoder();
      final bytes = encoder.encode(doc);
      expect(bytes.take(2), [0x1B, 0x40]);
      // GS ( k — QR function family (native when capabilities omit / default)
      expect(bytes, containsAllInOrder([0x1D, 0x28, 0x6B]));
      expect(encoder.lastQrMode, EscPosQrMode.native);

      final rasterEncoder = EscPosEncoder();
      rasterEncoder.encode(
        doc,
        capabilities: const PrinterCapabilities(
          supportsQr: false,
          supportsBitmap: true,
          isStub: false,
        ),
      );
      expect(rasterEncoder.lastQrMode, EscPosQrMode.raster);
    });

    test('registry labels Payment Block; controller updates paymentQr', () {
      expect(
        ComponentRegistry.find('receipt.qr')?.label,
        'Payment Block',
      );
      final controller = ReceiptCanvasController(
        ReceiptConfiguration.defaults(),
      );
      controller.updatePaymentQr(
        const PaymentQrConfig(mode: PaymentQrMode.asset, includeAmount: false),
      );
      expect(controller.draft.paymentQr.mode, PaymentQrMode.asset);
      expect(controller.draft.paymentQr.includeAmount, isFalse);
      expect(controller.isDirty, isTrue);
      controller.dispose();
    });

    test('receipt + restaurant payment fields JSON round-trip', () {
      final restaurant = RestaurantConfiguration.defaults().copyWith(
        upiPa: 'x@y',
        paymentQrBase64: 'abc',
      );
      final receipt = ReceiptConfiguration.defaults().copyWith(
        showQr: true,
        paymentQr: const PaymentQrConfig(
          mode: PaymentQrMode.uri,
          note: 'thanks',
        ),
      );
      expect(
        RestaurantConfiguration.fromJson(restaurant.toJson()).upiPa,
        'x@y',
      );
      expect(
        ReceiptConfiguration.fromJson(receipt.toJson()).paymentQr.note,
        'thanks',
      );
    });
  });
}
