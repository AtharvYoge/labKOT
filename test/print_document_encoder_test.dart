import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/billing/payment_method.dart';
import 'package:restaurant_pos/models/configuration/configuration_snapshot.dart';
import 'package:restaurant_pos/models/order_item.dart';
import 'package:restaurant_pos/models/order_model.dart';
import 'package:restaurant_pos/models/order_status.dart';
import 'package:restaurant_pos/models/printing/print_document.dart';
import 'package:restaurant_pos/models/restaurant_table.dart';
import 'package:restaurant_pos/models/table_status.dart';
import 'package:restaurant_pos/runtime/runtime.dart';
import 'package:restaurant_pos/services/printing/adapters/printer_adapter.dart';
import 'package:restaurant_pos/services/printing/esc_pos_encoder.dart';
import 'package:restaurant_pos/services/printing/esc_pos_qr.dart';
import 'package:restaurant_pos/services/printing/print_document_builder.dart';

void main() {
  group('PrintDocument', () {
    test('fromPlainText maps lines, separators, feeds, and trailing cut', () {
      const raw = 'LabKOT\n'
          '==============================\n'
          '\n'
          'Item A\n'
          '------------------------------\n'
          'TOTAL: 100.00\n';

      final doc = PrintDocument.fromPlainText(raw);

      expect(doc.charactersPerLine, 32);
      expect(doc.jobKind, PrintJobKind.receipt);
      expect(doc.blocks.whereType<PrintTextLine>().map((b) => b.text), [
        'LabKOT',
        'Item A',
        'TOTAL: 100.00',
      ]);
      expect(
        doc.blocks.whereType<PrintSeparator>().map((b) => b.character).toList(),
        ['=', '-'],
      );
      expect(doc.blocks.whereType<PrintFeed>(), isNotEmpty);
      expect(doc.blocks.last, isA<PrintCut>());
      expect((doc.blocks.last as PrintCut).partial, isTrue);
    });

    test('infers center align for space-padded title lines', () {
      final centered = '       RECEIPT       ';
      final doc = PrintDocument.fromPlainText(
        centered,
        appendCut: false,
      );
      final line = doc.blocks.whereType<PrintTextLine>().single;
      expect(line.align, PrintAlign.center);
      expect(line.text.trim(), 'RECEIPT');
    });
  });

  group('PrintDocumentBuilder', () {
    test('fromReceiptText wraps plain Receipt Runtime output', () {
      const text = 'Subtotal: 50.00\nTOTAL: 52.50\n';
      final doc = const PrintDocumentBuilder(charactersPerLine: 42)
          .fromReceiptText(text);
      expect(doc.charactersPerLine, 42);
      expect(doc.blocks.whereType<PrintTextLine>(), hasLength(2));
      expect(doc.blocks.last, isA<PrintCut>());
    });
  });

  group('EscPosEncoder', () {
    final encoder = EscPosEncoder();

    test('starts with ESC @ initialize', () {
      final bytes = encoder.encode(
        const PrintDocument(blocks: [PrintTextLine(text: 'Hi')]),
      );
      expect(bytes.take(2), [0x1B, 0x40]);
    });

    test('emits align, text UTF-8, LF, and restores left align', () {
      final bytes = encoder.encode(
        const PrintDocument(
          blocks: [
            PrintTextLine(text: 'Hi', align: PrintAlign.center),
          ],
        ),
      );
      // ESC @ | ESC a 1 | ESC E 0 | ESC ! 0 | H i LF | ESC a 0
      expect(bytes, containsAllInOrder([0x1B, 0x40]));
      expect(bytes, containsAllInOrder([0x1B, 0x61, 0x01])); // center
      expect(bytes, containsAllInOrder([0x48, 0x69, 0x0A])); // Hi\n
      expect(bytes, containsAllInOrder([0x1B, 0x61, 0x00])); // restore left
    });

    test('emits bold and size then restores', () {
      final bytes = encoder.encode(
        const PrintDocument(
          blocks: [
            PrintTextLine(
              text: 'A',
              bold: true,
              doubleHeight: true,
              doubleWidth: true,
            ),
          ],
        ),
      );
      expect(bytes, containsAllInOrder([0x1B, 0x45, 0x01])); // bold on
      expect(bytes, containsAllInOrder([0x1B, 0x21, 0x30])); // size bits
      expect(bytes, containsAllInOrder([0x1B, 0x45, 0x00])); // bold off
      expect(bytes, containsAllInOrder([0x1B, 0x21, 0x00])); // size off
    });

    test('separator fills charactersPerLine then LF', () {
      final bytes = encoder.encode(
        const PrintDocument(
          charactersPerLine: 8,
          blocks: [PrintSeparator(character: '-')],
        ),
      );
      final dashRun = List.filled(8, 0x2D); // '-'
      expect(bytes, containsAllInOrder([...dashRun, 0x0A]));
    });

    test('feed emits N line feeds; cut emits GS V', () {
      final bytes = encoder.encode(
        const PrintDocument(
          blocks: [
            PrintFeed(2),
            PrintCut(partial: true),
            PrintCut(partial: false),
          ],
        ),
      );
      expect(bytes, containsAllInOrder([0x0A, 0x0A]));
      expect(bytes, containsAllInOrder([0x1D, 0x56, 0x01]));
      expect(bytes, containsAllInOrder([0x1D, 0x56, 0x00]));
    });

    test('QR placeholder encodes ESC/POS QR or asset marker', () {
      final uriEncoder = EscPosEncoder();
      final uriBytes = uriEncoder.encode(
        const PrintDocument(
          blocks: [PrintQrPlaceholder(payload: 'upi://pay?pa=a@b')],
        ),
      );
      expect(uriBytes.take(2), [0x1B, 0x40]);
      expect(uriBytes, containsAllInOrder([0x1D, 0x28, 0x6B]));
      expect(uriEncoder.lastQrMode, EscPosQrMode.native);

      final assetEncoder = EscPosEncoder();
      final assetBytes = assetEncoder.encode(
        const PrintDocument(blocks: [PrintQrPlaceholder()]),
      );
      expect(String.fromCharCodes(assetBytes), contains('[QR image]'));
      expect(assetEncoder.lastQrMode, EscPosQrMode.textFallback);
    });

    test('QR selects raster when supportsBitmap and not supportsQr', () {
      final encoder = EscPosEncoder();
      final bytes = encoder.encode(
        const PrintDocument(
          blocks: [PrintQrPlaceholder(payload: 'upi://pay?pa=a@b')],
        ),
        capabilities: const PrinterCapabilities(
          supportsQr: false,
          supportsBitmap: true,
          isStub: false,
        ),
      );
      expect(encoder.lastQrMode, EscPosQrMode.raster);
      expect(bytes, containsAllInOrder([0x1D, 0x76, 0x30]));
      expect(bytes, isNot(containsAllInOrder([0x1D, 0x28, 0x6B])));
    });

    test('QR asset imageBytes rasters when bitmap supported', () {
      // 1x1 black PNG
      const pngBase64 =
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';
      final imageBytes = base64Decode(pngBase64);
      final encoder = EscPosEncoder();
      final bytes = encoder.encode(
        PrintDocument(
          blocks: [PrintQrPlaceholder(imageBytes: imageBytes)],
        ),
        capabilities: const PrinterCapabilities(
          supportsQr: false,
          supportsBitmap: true,
          isStub: false,
        ),
      );
      expect(encoder.lastQrMode, EscPosQrMode.raster);
      expect(bytes, containsAllInOrder([0x1D, 0x76, 0x30]));
    });

    test('receipt text → document → encode is a non-empty job with cut', () {
      const receipt = '==============================\n'
          '         LabKOT\n'
          '==============================\n'
          'Subtotal: 10.00\n'
          'TOTAL: 10.50\n';
      final doc = const PrintDocumentBuilder().fromReceiptText(receipt);
      final bytes = encoder.encode(doc);
      expect(bytes.length, greaterThan(20));
      expect(bytes.take(2), [0x1B, 0x40]);
      expect(bytes, containsAllInOrder([0x1D, 0x56, 0x01]));
    });
  });

  group('Step 7.1 — ReceiptRuntime → PrintDocument → ESC/POS', () {
    test('buildText output encodes without changing Runtime APIs', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      final snapshot = ConfigurationSnapshot.defaults();
      final context = RenderContext(
        snapshot: snapshot,
        screenSize: const Size(80, 80),
        platform: TargetPlatform.android,
      );
      final text = engine.receipt.buildText(
        context,
        snapshot.receipt,
        table: const RestaurantTable(
          id: 1,
          number: 1,
          seats: 2,
          status: TableStatus.billing,
        ),
        order: OrderModel(
          orderId: 'ord-print-1',
          tableNumber: 1,
          items: const [
            OrderItem(name: 'Idli', quantity: 2, unitPrice: 40),
          ],
          timestamp: DateTime(2026, 8, 4, 12),
          orderStatus: OrderStatus.ready,
        ),
        paymentMethod: PaymentMethod.upi,
        gstRate: 0.05,
      );

      final doc = const PrintDocumentBuilder().fromReceiptText(text);
      final bytes = EscPosEncoder().encode(doc);

      expect(text, contains('Idli'));
      expect(doc.blocks.whereType<PrintTextLine>(), isNotEmpty);
      expect(doc.blocks.last, isA<PrintCut>());
      expect(bytes.take(2), [0x1B, 0x40]);
      expect(bytes, containsAllInOrder([0x1D, 0x56, 0x01]));
      expect(String.fromCharCodes(bytes), contains('Idli'));
    });
  });
}
