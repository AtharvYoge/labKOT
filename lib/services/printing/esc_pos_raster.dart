import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Shared ESC/POS monochrome bit-image helpers (`GS v 0`).
abstract final class EscPosRaster {
  /// Packs a monochrome bitmap into ESC/POS `GS v 0 m=0` (normal density).
  static List<int> packMonochrome({
    required int width,
    required int height,
    required bool Function(int x, int y) isBlack,
  }) {
    final bytesPerRow = (width + 7) ~/ 8;
    final data = Uint8List(bytesPerRow * height);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (!isBlack(x, y)) continue;
        final index = y * bytesPerRow + (x >> 3);
        data[index] |= 0x80 >> (x & 7);
      }
    }
    return <int>[
      0x1D,
      0x76,
      0x30,
      0x00, // m = 0 normal
      bytesPerRow & 0xFF,
      (bytesPerRow >> 8) & 0xFF,
      height & 0xFF,
      (height >> 8) & 0xFF,
      ...data,
    ];
  }

  /// Decodes Base64 / data-URI image payloads; rejects empty placeholders.
  static List<int>? decodeAssetBase64(
    String? raw, {
    Set<String> placeholders = const {'placeholder-qr', 'placeholder'},
  }) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty || placeholders.contains(trimmed)) return null;
    var payload = trimmed;
    final comma = payload.indexOf(',');
    if (payload.startsWith('data:') && comma >= 0) {
      payload = payload.substring(comma + 1);
    }
    try {
      final bytes = base64Decode(payload);
      if (bytes.length < 8) return null;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  /// Typical thermal printable width for a characters-per-line setting.
  static int maxWidthDotsFor(int charactersPerLine) {
    // ~12 dots per column on 203 dpi 58/80 mm printers.
    final dots = charactersPerLine * 12;
    return dots.clamp(192, 576);
  }

  /// Decode → optional resize → grayscale image, or null on failure.
  static img.Image? decodeAndResize(
    List<int> bytes, {
    required int maxWidthDots,
  }) {
    try {
      final decoded = img.decodeImage(Uint8List.fromList(bytes));
      if (decoded == null) return null;
      var working = decoded;
      if (working.width > maxWidthDots) {
        working = img.copyResize(
          working,
          width: maxWidthDots,
          interpolation: img.Interpolation.average,
        );
      }
      return img.grayscale(working);
    } catch (_) {
      return null;
    }
  }
}
