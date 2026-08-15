import 'dart:convert';

import 'package:image/image.dart' as img;
import 'package:qr/qr.dart';

import 'adapters/printer_adapter.dart';
import 'esc_pos_raster.dart';

/// How a payment QR was emitted for an encode call.
enum EscPosQrMode {
  /// Epson-compatible `GS ( k` native QR.
  native,

  /// Raster bit-image via `GS v 0`.
  raster,

  /// Plain-text fallback when neither native nor raster is available.
  textFallback,
}

/// Result of [EscPosQrRenderer.render].
class EscPosQrRenderResult {
  const EscPosQrRenderResult({
    required this.mode,
    required this.bytes,
  });

  final EscPosQrMode mode;

  /// Body bytes only (no align / init). Caller wraps with ESC/POS framing.
  final List<int> bytes;
}

/// Capability-aware QR → ESC/POS body bytes (native or raster).
///
/// Selection (ReceiptRuntime / Configuration unchanged):
/// 1. Native QR when [PrinterCapabilities.supportsQr] and a URI payload exists
/// 2. Raster when [PrinterCapabilities.supportsBitmap] and a URI or image exists
/// 3. Text fallback otherwise ([PaymentQrConfig] URI vs asset already decided
///    upstream via `Pay:` lines / attached [imageBytes])
class EscPosQrRenderer {
  const EscPosQrRenderer({
    this.moduleSize = 6,
    this.quietZoneModules = 2,
    this.maxRasterWidthDots = 384,
  });

  /// Pixels per QR module (thermal ~203 dpi).
  final int moduleSize;

  /// Quiet zone in modules around the symbol.
  final int quietZoneModules;

  /// Cap raster width for 58 mm / 80 mm paper (dots).
  final int maxRasterWidthDots;

  EscPosQrRenderResult render({
    required String payload,
    List<int>? imageBytes,
    required PrinterCapabilities capabilities,
  }) {
    final hasUri = payload.trim().isNotEmpty;
    final hasImage = imageBytes != null && imageBytes.isNotEmpty;

    if (capabilities.supportsQr && hasUri) {
      return EscPosQrRenderResult(
        mode: EscPosQrMode.native,
        bytes: nativeQrCommands(payload.trim()),
      );
    }

    if (capabilities.supportsBitmap) {
      final raster = hasImage
          ? rasterFromImageBytes(imageBytes)
          : (hasUri ? rasterFromPayload(payload.trim()) : null);
      if (raster != null && raster.isNotEmpty) {
        return EscPosQrRenderResult(
          mode: EscPosQrMode.raster,
          bytes: [...raster, 0x0A],
        );
      }
    }

    final text = hasUri ? payload.trim() : '[QR image]';
    return EscPosQrRenderResult(
      mode: EscPosQrMode.textFallback,
      bytes: [...utf8.encode(text), 0x0A],
    );
  }

  /// Epson `GS ( k` QR Model 2 command stream (includes trailing LF).
  List<int> nativeQrCommands(String payload) {
    final out = <int>[];
    final data = utf8.encode(payload);
    out.addAll(const [0x1D, 0x28, 0x6B, 0x04, 0x00, 0x31, 0x41, 0x32, 0x00]);
    out.addAll(const [0x1D, 0x28, 0x6B, 0x03, 0x00, 0x31, 0x43, 0x04]);
    out.addAll(const [0x1D, 0x28, 0x6B, 0x03, 0x00, 0x31, 0x45, 0x30]);
    final storeLen = data.length + 3;
    out.addAll([
      0x1D,
      0x28,
      0x6B,
      storeLen & 0xFF,
      (storeLen >> 8) & 0xFF,
      0x31,
      0x50,
      0x30,
    ]);
    out.addAll(data);
    out.addAll(const [0x1D, 0x28, 0x6B, 0x03, 0x00, 0x31, 0x51, 0x30]);
    out.add(0x0A);
    return out;
  }

  /// Builds `GS v 0` bytes for a payment URI QR matrix.
  List<int>? rasterFromPayload(String payload) {
    if (payload.isEmpty) return null;
    try {
      final qrCode = QrCode.fromData(
        data: payload,
        errorCorrectLevel: QrErrorCorrectLevel.L,
      );
      final qrImage = QrImage(qrCode);
      final modules = qrImage.moduleCount;
      final quiet = quietZoneModules < 0 ? 0 : quietZoneModules;
      var scale = moduleSize.clamp(2, 16);
      final cell = modules + quiet * 2;
      if (cell * scale > maxRasterWidthDots) {
        scale = (maxRasterWidthDots ~/ cell).clamp(2, scale);
      }
      final width = cell * scale;
      final height = width;
      return EscPosRaster.packMonochrome(
        width: width,
        height: height,
        isBlack: (x, y) {
          final mx = x ~/ scale - quiet;
          final my = y ~/ scale - quiet;
          if (mx < 0 || my < 0 || mx >= modules || my >= modules) {
            return false;
          }
          return qrImage.isDark(my, mx);
        },
      );
    } catch (_) {
      return null;
    }
  }

  /// Decodes PNG/JPEG bytes to a monochrome `GS v 0` raster.
  List<int>? rasterFromImageBytes(List<int> bytes) {
    final gray = EscPosRaster.decodeAndResize(
      bytes,
      maxWidthDots: maxRasterWidthDots,
    );
    if (gray == null) return null;
    return EscPosRaster.packMonochrome(
      width: gray.width,
      height: gray.height,
      isBlack: (x, y) {
        final p = gray.getPixel(x, y);
        return img.getLuminance(p) < 128;
      },
    );
  }

  /// Packs a monochrome bitmap into ESC/POS `GS v 0 m=0` (normal density).
  List<int> packMonochrome({
    required int width,
    required int height,
    required bool Function(int x, int y) isBlack,
  }) =>
      EscPosRaster.packMonochrome(
        width: width,
        height: height,
        isBlack: isBlack,
      );

  /// Decodes restaurant `paymentQrBase64` when it is real image data.
  static List<int>? decodeAssetBase64(String? raw) =>
      EscPosRaster.decodeAssetBase64(raw);
}
