import '../../../models/printing/printer_types.dart';

/// Connection lifecycle for a [PrinterAdapter] (session-only).
enum PrinterConnectionState {
  disconnected,
  connecting,
  connected,
  disconnecting,
  error,
}

extension PrinterConnectionStateX on PrinterConnectionState {
  String get label => switch (this) {
        PrinterConnectionState.disconnected => 'Disconnected',
        PrinterConnectionState.connecting => 'Connecting',
        PrinterConnectionState.connected => 'Connected',
        PrinterConnectionState.disconnecting => 'Disconnecting',
        PrinterConnectionState.error => 'Error',
      };

  bool get isConnected => this == PrinterConnectionState.connected;
}

/// Declared printer features — stubs report conservative defaults.
class PrinterCapabilities {
  const PrinterCapabilities({
    this.supportsCut = true,
    this.supportsQr = false,
    this.supportsBold = true,
    this.supportsBitmap = false,
    this.supportsCashDrawer = false,
    this.defaultCharactersPerLine = 32,
    this.isStub = true,
  });

  final bool supportsCut;

  /// Native ESC/POS QR (`GS ( k`). When false, encoder may rasterize.
  final bool supportsQr;
  final bool supportsBold;

  /// Raster bit-images (`GS v 0`) for QR fallback / uploaded assets.
  final bool supportsBitmap;

  /// Cash-drawer kick via `ESC p` pulse.
  final bool supportsCashDrawer;
  final int defaultCharactersPerLine;

  /// True for stub adapters (simulated). Production transports are non-stub.
  final bool isStub;
}

/// Outcome of delivering ESC/POS bytes through an adapter.
class PrinterWriteResult {
  const PrinterWriteResult({
    required this.accepted,
    required this.byteCount,
    required this.wasStub,
    this.message,
  });

  final bool accepted;
  final int byteCount;
  final bool wasStub;
  final String? message;
}

/// Transport-agnostic sink for already-encoded ESC/POS bytes.
///
/// Implementations own connection lifecycle and capability reporting.
/// USB / LAN / Bluetooth use production adapters.
abstract class PrinterAdapter {
  String get id;
  String get displayName;
  PrinterTransportKind get transport;
  PrinterConnectionState get connectionState;
  PrinterCapabilities get capabilities;

  Future<void> connect();
  Future<void> disconnect();

  /// Deliver ESC/POS [bytes]. Must not re-encode documents.
  Future<PrinterWriteResult> write(List<int> bytes);

  /// Probe live status without requiring a prior [connect] (stubs may no-op).
  Future<PrinterStatus> probeStatus();
}
