import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'adapters/printer_adapter.dart';
import 'esc_pos_raster.dart';

/// How a receipt logo was emitted for an encode call.
enum EscPosLogoMode {
  /// Raster bit-image via `GS v 0`.
  raster,

  /// Plain-text fallback when bitmap is unsupported or decode fails.
  textFallback,

  /// Logo omitted (no image / not visible).
  skipped,
}

/// Result of [EscPosLogoRenderer.render].
class EscPosLogoRenderResult {
  const EscPosLogoRenderResult({
    required this.mode,
    required this.bytes,
  });

  final EscPosLogoMode mode;
  final List<int> bytes;
}

/// In-memory cache of preprocessed logo → ESC/POS raster bytes.
class EscPosLogoCache {
  EscPosLogoCache({this.maxEntries = 16});

  final int maxEntries;
  final Map<String, List<int>> _entries = {};
  int hits = 0;
  int misses = 0;

  int get length => _entries.length;

  List<int>? operator [](String key) {
    final value = _entries[key];
    if (value == null) {
      misses++;
      return null;
    }
    hits++;
    return value;
  }

  void operator []=(String key, List<int> value) {
    if (_entries.length >= maxEntries && !_entries.containsKey(key)) {
      _entries.remove(_entries.keys.first);
    }
    _entries[key] = value;
  }

  void clear() {
    _entries.clear();
    hits = 0;
    misses = 0;
  }

  /// Stable key from source bytes + render parameters.
  static String keyFor({
    required List<int> sourceBytes,
    required int maxWidthDots,
    required int threshold,
    required bool dither,
  }) {
    return '${sourceBytes.length}:'
        '${_fnv1a(sourceBytes)}:'
        '$maxWidthDots:$threshold:${dither ? 1 : 0}';
  }

  static int _fnv1a(List<int> bytes) {
    var hash = 0x811c9dc5;
    for (final b in bytes) {
      hash ^= b & 0xff;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash;
  }
}

/// Capability-aware logo → ESC/POS body bytes with preprocess + cache.
///
/// Pipeline: decode → resize → grayscale → threshold/dither → `GS v 0`.
/// Requires [PrinterCapabilities.supportsBitmap]; otherwise text fallback.
class EscPosLogoRenderer {
  EscPosLogoRenderer({
    EscPosLogoCache? cache,
    this.threshold = 128,
    this.dither = true,
    this.maxWidthDots,
  }) : cache = cache ?? EscPosLogoCache();

  final EscPosLogoCache cache;

  /// Luminance cutoff when [dither] is false (0–255).
  final int threshold;

  /// Floyd–Steinberg dither for smoother thermal logos.
  final bool dither;

  /// Override max raster width; defaults from characters-per-line.
  final int? maxWidthDots;

  EscPosLogoRenderResult render({
    List<int>? imageBytes,
    required PrinterCapabilities capabilities,
    int charactersPerLine = 32,
  }) {
    final hasImage = imageBytes != null && imageBytes.isNotEmpty;
    if (!hasImage) {
      return const EscPosLogoRenderResult(
        mode: EscPosLogoMode.skipped,
        bytes: [],
      );
    }

    if (!capabilities.supportsBitmap) {
      return EscPosLogoRenderResult(
        mode: EscPosLogoMode.textFallback,
        bytes: [...utf8LogoMarker(), 0x0A],
      );
    }

    final width = maxWidthDots ?? EscPosRaster.maxWidthDotsFor(charactersPerLine);
    final key = EscPosLogoCache.keyFor(
      sourceBytes: imageBytes,
      maxWidthDots: width,
      threshold: threshold,
      dither: dither,
    );
    final cached = cache[key];
    if (cached != null) {
      return EscPosLogoRenderResult(
        mode: EscPosLogoMode.raster,
        bytes: [...cached, 0x0A],
      );
    }

    final raster = preprocessToRaster(
      imageBytes,
      maxWidthDots: width,
    );
    if (raster == null || raster.isEmpty) {
      return EscPosLogoRenderResult(
        mode: EscPosLogoMode.textFallback,
        bytes: [...utf8LogoMarker(), 0x0A],
      );
    }
    cache[key] = raster;
    return EscPosLogoRenderResult(
      mode: EscPosLogoMode.raster,
      bytes: [...raster, 0x0A],
    );
  }

  /// Decode / resize / monochrome / pack — no cache write.
  List<int>? preprocessToRaster(
    List<int> imageBytes, {
    required int maxWidthDots,
  }) {
    final gray = EscPosRaster.decodeAndResize(
      imageBytes,
      maxWidthDots: maxWidthDots,
    );
    if (gray == null) return null;
    final mono = dither
        ? _floydSteinberg(gray)
        : _threshold(gray, threshold.clamp(0, 255));
    return EscPosRaster.packMonochrome(
      width: mono.width,
      height: mono.height,
      isBlack: (x, y) => img.getLuminance(mono.getPixel(x, y)) < 128,
    );
  }

  static List<int> utf8LogoMarker() =>
      const [0x5B, 0x6C, 0x6F, 0x67, 0x6F, 0x5D]; // [logo]

  /// Simple threshold to black/white (0 or 255).
  img.Image _threshold(img.Image gray, int cutoff) {
    final out = img.Image(width: gray.width, height: gray.height);
    for (var y = 0; y < gray.height; y++) {
      for (var x = 0; x < gray.width; x++) {
        final lum = img.getLuminance(gray.getPixel(x, y));
        final v = lum < cutoff ? 0 : 255;
        out.setPixelRgb(x, y, v, v, v);
      }
    }
    return out;
  }

  /// Floyd–Steinberg dithering on a grayscale image → B/W.
  img.Image _floydSteinberg(img.Image gray) {
    final w = gray.width;
    final h = gray.height;
    final buffer = List.generate(
      h,
      (y) => Float64List(w),
    );
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        buffer[y][x] = img.getLuminance(gray.getPixel(x, y)).toDouble();
      }
    }
    final out = img.Image(width: w, height: h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final old = buffer[y][x].clamp(0.0, 255.0);
        final neu = old < 128 ? 0.0 : 255.0;
        final err = old - neu;
        final v = neu.toInt();
        out.setPixelRgb(x, y, v, v, v);
        if (x + 1 < w) buffer[y][x + 1] += err * 7 / 16;
        if (y + 1 < h) {
          if (x > 0) buffer[y + 1][x - 1] += err * 3 / 16;
          buffer[y + 1][x] += err * 5 / 16;
          if (x + 1 < w) buffer[y + 1][x + 1] += err * 1 / 16;
        }
      }
    }
    return out;
  }
}
