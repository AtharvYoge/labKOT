import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:restaurant_pos/models/printing/print_document.dart';
import 'package:restaurant_pos/services/printing/adapters/printer_adapter.dart';
import 'package:restaurant_pos/services/printing/esc_pos_encoder.dart';
import 'package:restaurant_pos/services/printing/esc_pos_qr.dart';
import 'package:restaurant_pos/services/printing/print_document_builder.dart';

void main() {
  group('EscPosQrRenderer', () {
    const renderer = EscPosQrRenderer(moduleSize: 4, quietZoneModules: 1);

    test('native mode when supportsQr and URI present', () {
      final result = renderer.render(
        payload: 'upi://pay?pa=shop@upi',
        capabilities: const PrinterCapabilities(
          supportsQr: true,
          supportsBitmap: true,
          isStub: false,
        ),
      );
      expect(result.mode, EscPosQrMode.native);
      expect(result.bytes, containsAllInOrder([0x1D, 0x28, 0x6B]));
    });

    test('raster mode when only bitmap supported', () {
      final result = renderer.render(
        payload: 'upi://pay?pa=shop@upi&am=10.00',
        capabilities: const PrinterCapabilities(
          supportsQr: false,
          supportsBitmap: true,
          isStub: false,
        ),
      );
      expect(result.mode, EscPosQrMode.raster);
      expect(result.bytes, containsAllInOrder([0x1D, 0x76, 0x30]));
      // Width/height header present after GS v 0 m
      expect(result.bytes.length, greaterThan(20));
    });

    test('prefers native over raster when both supported', () {
      final result = renderer.render(
        payload: 'https://pay.example/r/1',
        capabilities: const PrinterCapabilities(
          supportsQr: true,
          supportsBitmap: true,
          isStub: false,
        ),
      );
      expect(result.mode, EscPosQrMode.native);
    });

    test('asset imageBytes raster without URI', () {
      final png = img.encodePng(
        img.Image(width: 8, height: 8)..clear(img.ColorRgb8(0, 0, 0)),
      );
      final result = renderer.render(
        payload: '',
        imageBytes: png,
        capabilities: const PrinterCapabilities(
          supportsQr: true,
          supportsBitmap: true,
          isStub: false,
        ),
      );
      expect(result.mode, EscPosQrMode.raster);
      expect(result.bytes, containsAllInOrder([0x1D, 0x76, 0x30]));
    });

    test('text fallback when neither capability available', () {
      final result = renderer.render(
        payload: 'upi://pay?pa=a@b',
        capabilities: const PrinterCapabilities(
          supportsQr: false,
          supportsBitmap: false,
        ),
      );
      expect(result.mode, EscPosQrMode.textFallback);
      expect(utf8.decode(result.bytes), contains('upi://pay?pa=a@b'));
    });

    test('decodeAssetBase64 rejects placeholder and accepts PNG', () {
      expect(EscPosQrRenderer.decodeAssetBase64('placeholder-qr'), isNull);
      expect(EscPosQrRenderer.decodeAssetBase64(null), isNull);
      final png = img.encodePng(img.Image(width: 2, height: 2));
      final encoded = base64Encode(png);
      expect(EscPosQrRenderer.decodeAssetBase64(encoded), isNotNull);
      expect(
        EscPosQrRenderer.decodeAssetBase64('data:image/png;base64,$encoded'),
        isNotNull,
      );
    });
  });

  group('PrintDocument QR enrichment', () {
    test('attachingQrImage fills empty placeholders only', () {
      final doc = PrintDocument.fromPlainText(
        'Scan to pay\nPay: [QR image]\nPay: upi://pay?pa=a@b\n',
        appendCut: false,
      );
      final qrs = doc.blocks.whereType<PrintQrPlaceholder>().toList();
      expect(qrs, hasLength(2));
      expect(qrs[0].hasUri, isFalse);
      expect(qrs[1].hasUri, isTrue);

      final enriched = doc.attachingQrImage([1, 2, 3, 4, 5, 6, 7, 8]);
      final next = enriched.blocks.whereType<PrintQrPlaceholder>().toList();
      expect(next[0].hasImage, isTrue);
      expect(next[1].hasImage, isFalse);
      expect(next[1].payload, 'upi://pay?pa=a@b');
    });

    test('builder accepts qrImageBytes', () {
      final doc = const PrintDocumentBuilder().fromReceiptText(
        'Pay: [QR image]\n',
        appendCut: false,
        qrImageBytes: List.filled(16, 0),
      );
      expect(
        doc.blocks.whereType<PrintQrPlaceholder>().single.hasImage,
        isTrue,
      );
    });
  });

  group('EscPosEncoder capability selection', () {
    test('LAN-like caps → native; USB/BT-like caps → raster', () {
      const doc = PrintDocument(
        blocks: [PrintQrPlaceholder(payload: 'upi://pay?pa=merchant@oksbi')],
      );

      final lan = EscPosEncoder();
      lan.encode(
        doc,
        capabilities: const PrinterCapabilities(
          supportsQr: true,
          supportsBitmap: true,
          isStub: false,
        ),
      );
      expect(lan.lastQrMode, EscPosQrMode.native);

      final usb = EscPosEncoder();
      final usbBytes = usb.encode(
        doc,
        capabilities: const PrinterCapabilities(
          supportsQr: false,
          supportsBitmap: true,
          isStub: false,
        ),
      );
      expect(usb.lastQrMode, EscPosQrMode.raster);
      expect(usbBytes, containsAllInOrder([0x1D, 0x76, 0x30]));
    });
  });
}
