import '../../../models/printing/printer_types.dart';
import 'printer_adapter.dart';

/// Shared stub adapter — accepts ESC/POS bytes in memory, no hardware I/O.
///
/// USB / LAN / Bluetooth subclasses only specialize [transport] and
/// [capabilities]; they do not open platform channels.
class StubPrinterAdapter implements PrinterAdapter {
  StubPrinterAdapter({
    required this.id,
    required this.displayName,
    required this.transport,
    this.online = true,
    int charactersPerLine = 32,
    bool supportsQr = false,
    bool supportsCashDrawer = false,
    this._connectDelay = const Duration(milliseconds: 8),
  }) : _capabilities = PrinterCapabilities(
          defaultCharactersPerLine: charactersPerLine,
          supportsQr: supportsQr,
          supportsCashDrawer: supportsCashDrawer,
          isStub: true,
        );

  @override
  final String id;

  @override
  final String displayName;

  @override
  final PrinterTransportKind transport;

  /// When false, [connect] ends in [PrinterConnectionState.error].
  bool online;

  final PrinterCapabilities _capabilities;
  final Duration _connectDelay;

  PrinterConnectionState _connectionState =
      PrinterConnectionState.disconnected;
  List<int> _lastWrittenBytes = const [];
  int _writeCount = 0;
  bool _failNextWrite = false;
  String? _lastError;

  @override
  PrinterConnectionState get connectionState => _connectionState;

  @override
  PrinterCapabilities get capabilities => _capabilities;

  /// Last payload accepted by [write] (tests / diagnostics).
  List<int> get lastWrittenBytes => _lastWrittenBytes;

  int get writeCount => _writeCount;

  String? get lastError => _lastError;

  /// Test helper — next [write] rejects once.
  void failNextWrite([bool value = true]) => _failNextWrite = value;

  /// Test helper — flip online for reconnect / offline→online scenarios.
  void setOnlineForTesting(bool value) => online = value;

  @override
  Future<void> connect() async {
    if (_connectionState == PrinterConnectionState.connected) return;
    _connectionState = PrinterConnectionState.connecting;
    _lastError = null;
    await Future<void>.delayed(_connectDelay);
    if (!online) {
      _connectionState = PrinterConnectionState.error;
      _lastError = 'Stub ${transport.label} adapter offline';
      throw StateError(_lastError!);
    }
    _connectionState = PrinterConnectionState.connected;
  }

  @override
  Future<void> disconnect() async {
    if (_connectionState == PrinterConnectionState.disconnected) return;
    _connectionState = PrinterConnectionState.disconnecting;
    await Future<void>.delayed(const Duration(milliseconds: 4));
    _connectionState = PrinterConnectionState.disconnected;
    _lastError = null;
  }

  @override
  Future<PrinterWriteResult> write(List<int> bytes) async {
    if (_connectionState != PrinterConnectionState.connected) {
      return PrinterWriteResult(
        accepted: false,
        byteCount: 0,
        wasStub: true,
        message: 'Not connected (${_connectionState.label})',
      );
    }
    if (_failNextWrite) {
      _failNextWrite = false;
      _lastError = 'Stub write rejected';
      return PrinterWriteResult(
        accepted: false,
        byteCount: 0,
        wasStub: true,
        message: _lastError,
      );
    }
    _lastWrittenBytes = List<int>.unmodifiable(bytes);
    _writeCount++;
    return PrinterWriteResult(
      accepted: true,
      byteCount: bytes.length,
      wasStub: true,
      message: 'Accepted by stub ${transport.label} adapter',
    );
  }

  @override
  Future<PrinterStatus> probeStatus() async {
    if (!online) return PrinterStatus.offline;
    return switch (_connectionState) {
      PrinterConnectionState.connected => PrinterStatus.ready,
      PrinterConnectionState.error => PrinterStatus.error,
      PrinterConnectionState.connecting ||
      PrinterConnectionState.disconnecting =>
        PrinterStatus.busy,
      PrinterConnectionState.disconnected => PrinterStatus.unknown,
    };
  }
}

/// Stub USB adapter — tests / simulation only.
///
/// Production USB delivery uses [UsbPrinterAdapter] via
/// [PrinterAdapterFactory.create].
class StubUsbPrinterAdapter extends StubPrinterAdapter {
  StubUsbPrinterAdapter({
    required super.id,
    required super.displayName,
    super.online,
    super.charactersPerLine,
  }) : super(
          transport: PrinterTransportKind.usb,
          supportsCashDrawer: true,
        );
}

/// Stub LAN adapter — tests only.
///
/// Production LAN delivery uses [LanPrinterAdapter] via
/// [PrinterAdapterFactory.create].
class StubLanPrinterAdapter extends StubPrinterAdapter {
  StubLanPrinterAdapter({
    required super.id,
    required super.displayName,
    super.online,
    super.charactersPerLine = 42,
  }) : super(
          transport: PrinterTransportKind.lan,
          supportsQr: true,
          supportsCashDrawer: true,
        );
}

/// Stub Bluetooth adapter — tests / simulation only.
///
/// Production Bluetooth delivery uses [BluetoothPrinterAdapter] via
/// [PrinterAdapterFactory.create].
class StubBluetoothPrinterAdapter extends StubPrinterAdapter {
  StubBluetoothPrinterAdapter({
    required super.id,
    required super.displayName,
    super.online,
    super.charactersPerLine,
  }) : super(
          transport: PrinterTransportKind.bluetooth,
          supportsCashDrawer: true,
        );
}

/// In-process simulated adapter (Studio discover defaults).
class StubSimulatedPrinterAdapter extends StubPrinterAdapter {
  StubSimulatedPrinterAdapter({
    required super.id,
    required super.displayName,
    super.online,
    super.charactersPerLine,
  }) : super(
          transport: PrinterTransportKind.simulated,
          supportsCashDrawer: true,
        );
}
