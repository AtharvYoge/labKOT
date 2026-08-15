import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:restaurant_pos/models/printing/print_document.dart';
import 'package:restaurant_pos/services/printing/adapters/printer_adapter.dart';
import 'package:restaurant_pos/services/printing/esc_pos_encoder.dart';
import 'package:restaurant_pos/services/printing/esc_pos_logo.dart';
import 'package:restaurant_pos/services/printing/esc_pos_raster.dart';
import 'package:restaurant_pos/services/printing/print_document_builder.dart';

List<int> _pngBytes({int width = 24, int height = 16, int shade = 0}) {
  final image = img.Image(width: width, height: height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      image.setPixelRgb(x, y, shade, shade, shade);
    }
  }
  return img.encodePng(image);
}

void main() {
  group('EscPosLogoRenderer', () {
    test('rasters logo when supportsBitmap', () {
      final renderer = EscPosLogoRenderer(dither: false, threshold: 128);
      final result = renderer.render(
        imageBytes: _pngBytes(shade: 0),
        capabilities: const PrinterCapabilities(
          supportsBitmap: true,
          isStub: false,
        ),
      );
      expect(result.mode, EscPosLogoMode.raster);
      expect(result.bytes, containsAllInOrder([0x1D, 0x76, 0x30]));
      expect(renderer.cache.length, 1);
      expect(renderer.cache.misses, 1);
    });

    test('caches preprocess results across encodes', () {
      final renderer = EscPosLogoRenderer(dither: false);
      final bytes = _pngBytes(width: 32, height: 8, shade: 40);
      const caps = PrinterCapabilities(supportsBitmap: true, isStub: false);

      renderer.render(imageBytes: bytes, capabilities: caps);
      renderer.render(imageBytes: bytes, capabilities: caps);
      renderer.render(imageBytes: bytes, capabilities: caps);

      expect(renderer.cache.length, 1);
      expect(renderer.cache.misses, 1);
      expect(renderer.cache.hits, 2);
    });

    test('text fallback when bitmap unsupported', () {
      final renderer = EscPosLogoRenderer();
      final result = renderer.render(
        imageBytes: _pngBytes(),
        capabilities: const PrinterCapabilities(supportsBitmap: false),
      );
      expect(result.mode, EscPosLogoMode.textFallback);
      expect(utf8.decode(result.bytes), contains('[logo]'));
      expect(renderer.cache.length, 0);
    });

    test('skips when no image bytes', () {
      final result = EscPosLogoRenderer().render(
        imageBytes: null,
        capabilities: const PrinterCapabilities(supportsBitmap: true),
      );
      expect(result.mode, EscPosLogoMode.skipped);
      expect(result.bytes, isEmpty);
    });

    test('preprocess resizes wide images to max width', () {
      final renderer = EscPosLogoRenderer(dither: false, maxWidthDots: 64);
      final raster = renderer.preprocessToRaster(
        _pngBytes(width: 200, height: 40, shade: 10),
        maxWidthDots: 64,
      );
      expect(raster, isNotNull);
      // GS v 0 header: xL xH = bytesPerRow = ceil(64/8)=8
      expect(raster![4], 8);
      expect(raster[5], 0);
    });
  });

  group('PrintDocument logo', () {
    test('fromPlainText maps Logo marker to PrintLogo', () {
      final doc = PrintDocument.fromPlainText(
        'Logo: [image]\nLabKOT\n',
        appendCut: false,
      );
      expect(doc.blocks.whereType<PrintLogo>(), hasLength(1));
      expect(doc.blocks.whereType<PrintTextLine>().single.text, 'LabKOT');
    });

    test('builder attaches logo bytes to placeholder', () {
      final png = _pngBytes();
      final doc = const PrintDocumentBuilder().fromReceiptText(
        'Logo: [image]\nTOTAL: 1.00\n',
        appendCut: false,
        logoImageBytes: png,
      );
      expect(doc.blocks.whereType<PrintLogo>().single.hasImage, isTrue);
    });

    test('EscPosEncoder emits raster for logo with bitmap caps', () {
      final encoder = EscPosEncoder(logoRenderer: EscPosLogoRenderer(dither: false));
      final bytes = encoder.encode(
        PrintDocument(
          blocks: [PrintLogo(imageBytes: _pngBytes(shade: 0))],
        ),
        capabilities: const PrinterCapabilities(
          supportsBitmap: true,
          isStub: false,
        ),
      );
      expect(encoder.lastLogoMode, EscPosLogoMode.raster);
      expect(bytes, containsAllInOrder([0x1D, 0x76, 0x30]));
      expect(encoder.logoCache.length, 1);
    });
  });

  group('EscPosRaster', () {
    test('rejects placeholder logo strings', () {
      expect(EscPosRaster.decodeAssetBase64('placeholder'), isNull);
      expect(EscPosRaster.decodeAssetBase64('placeholder-qr'), isNull);
      final encoded = base64Encode(_pngBytes());
      expect(EscPosRaster.decodeAssetBase64(encoded), isNotNull);
    });

    test('maxWidthDotsFor scales with charactersPerLine', () {
      expect(EscPosRaster.maxWidthDotsFor(32), 384);
      expect(EscPosRaster.maxWidthDotsFor(48), 576);
    });
  });
}
