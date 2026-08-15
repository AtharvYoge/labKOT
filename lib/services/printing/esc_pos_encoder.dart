import 'dart:convert';

import '../../models/printing/print_document.dart';
import 'adapters/printer_adapter.dart';
import 'esc_pos_cash_drawer.dart';
import 'esc_pos_logo.dart';
import 'esc_pos_qr.dart';

/// Encodes a [PrintDocument] into ESC/POS command bytes.
///
/// Transport-agnostic: returns a byte list suitable for USB / Bluetooth / LAN
/// writers. Performs no discovery or I/O.
///
/// QR / logo blocks select output from [PrinterCapabilities] via
/// [EscPosQrRenderer] / [EscPosLogoRenderer] — see [lastQrMode] / [lastLogoMode].
class EscPosEncoder {
  EscPosEncoder({
    EscPosQrRenderer? qrRenderer,
    EscPosLogoRenderer? logoRenderer,
  })  : _qrRenderer = qrRenderer ?? const EscPosQrRenderer(),
        _logoRenderer = logoRenderer ?? EscPosLogoRenderer();

  final EscPosQrRenderer _qrRenderer;
  final EscPosLogoRenderer _logoRenderer;

  /// Mode used for the most recent QR block (null if none encoded).
  EscPosQrMode? lastQrMode;

  /// Mode used for the most recent logo block (null if none encoded).
  EscPosLogoMode? lastLogoMode;

  /// Shared logo raster cache (preprocess results).
  EscPosLogoCache get logoCache => _logoRenderer.cache;

  /// ESC/POS cash-drawer pulse job (`ESC @` + `ESC p`) — no I/O.
  List<int> encodeCashDrawerPulse([
    CashDrawerPulse pulse = CashDrawerPulse.standard,
  ]) =>
      EscPosCashDrawer.pulseJob(pulse);

  /// Initialize → body → (caller-supplied feed/cut blocks).
  ///
  /// When [capabilities] is null, URI QR defaults to native ESC/POS (legacy
  /// preview path). Pass adapter capabilities for production delivery.
  List<int> encode(
    PrintDocument document, {
    PrinterCapabilities? capabilities,
  }) {
    lastQrMode = null;
    lastLogoMode = null;
    final caps = capabilities ??
        const PrinterCapabilities(
          supportsQr: true,
          supportsBitmap: false,
          isStub: true,
        );
    final out = <int>[];
    // ESC @ — initialize printer.
    out.addAll(const [0x1B, 0x40]);

    for (final block in document.blocks) {
      switch (block) {
        case PrintTextLine(
            :final text,
            :final align,
            :final bold,
            :final doubleHeight,
            :final doubleWidth,
          ):
          _writeAlign(out, align);
          _writeBold(out, bold);
          _writeSize(out, doubleHeight: doubleHeight, doubleWidth: doubleWidth);
          out.addAll(utf8.encode(text));
          out.add(0x0A); // LF
          // Restore defaults after styled line so following lines stay normal.
          if (bold) _writeBold(out, false);
          if (doubleHeight || doubleWidth) {
            _writeSize(out, doubleHeight: false, doubleWidth: false);
          }
          if (align != PrintAlign.left) _writeAlign(out, PrintAlign.left);
        case PrintFeed(:final lines):
          final n = lines < 0 ? 0 : lines;
          for (var i = 0; i < n; i++) {
            out.add(0x0A);
          }
        case PrintSeparator(:final character):
          final ch = character.isEmpty ? '-' : character.substring(0, 1);
          final width = document.charactersPerLine.clamp(1, 64);
          _writeAlign(out, PrintAlign.left);
          out.addAll(utf8.encode(ch * width));
          out.add(0x0A);
        case PrintCut(:final partial):
          // GS V m — m=0 full cut, m=1 partial cut (common ESC/POS).
          out.addAll([0x1D, 0x56, partial ? 0x01 : 0x00]);
        case PrintQrPlaceholder(:final payload, :final imageBytes):
          _writeAlign(out, PrintAlign.center);
          final rendered = _qrRenderer.render(
            payload: payload,
            imageBytes: imageBytes,
            capabilities: caps,
          );
          lastQrMode = rendered.mode;
          out.addAll(rendered.bytes);
          _writeAlign(out, PrintAlign.left);
        case PrintLogo(:final imageBytes, :final align):
          _writeAlign(out, align);
          final rendered = _logoRenderer.render(
            imageBytes: imageBytes,
            capabilities: caps,
            charactersPerLine: document.charactersPerLine,
          );
          lastLogoMode = rendered.mode;
          out.addAll(rendered.bytes);
          if (align != PrintAlign.left) _writeAlign(out, PrintAlign.left);
      }
    }
    return out;
  }

  void _writeAlign(List<int> out, PrintAlign align) {
    // ESC a n
    final n = switch (align) {
      PrintAlign.left => 0,
      PrintAlign.center => 1,
      PrintAlign.right => 2,
    };
    out.addAll([0x1B, 0x61, n]);
  }

  void _writeBold(List<int> out, bool enabled) {
    // ESC E n
    out.addAll([0x1B, 0x45, enabled ? 1 : 0]);
  }

  void _writeSize(
    List<int> out, {
    required bool doubleHeight,
    required bool doubleWidth,
  }) {
    // ESC ! n — bit 4 = double height, bit 5 = double width.
    var n = 0;
    if (doubleHeight) n |= 0x10;
    if (doubleWidth) n |= 0x20;
    out.addAll([0x1B, 0x21, n]);
  }
}
