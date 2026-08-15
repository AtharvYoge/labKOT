import 'dart:typed_data';

import '../../../../models/printing/printer_types.dart';
import '../printer_adapter.dart';
import 'platform_usb_printer_port.dart';
import 'usb_printer_port.dart';

/// Production USB [PrinterAdapter] — delivers ESC/POS bytes over USB host.
///
/// Uses [UsbPrinterPort] (Android UsbManager bulk OUT by default). Does not
/// re-encode documents; [write] forwards the caller's byte list as-is.
/// LAN / Bluetooth / simulated transports remain stub adapters.
class UsbPrinterAdapter implements PrinterAdapter {
  UsbPrinterAdapter({
    required this.id,
    required this.displayName,
    UsbPrinterPort? port,
    int charactersPerLine = 32,
    bool supportsQr = false,
    String? platformDeviceId,
  })  : _port = port ?? PlatformUsbPrinterPort.instance,
        _platformDeviceId = platformDeviceId ?? id,
        _capabilities = PrinterCapabilities(
          defaultCharactersPerLine: charactersPerLine,
          supportsQr: supportsQr,
          supportsCut: true,
          supportsBold: true,
          supportsBitmap: true,
          supportsCashDrawer: true,
          isStub: false,
        );

  @override
  final String id;

  @override
  final String displayName;

  final UsbPrinterPort _port;
  final String _platformDeviceId;
  final PrinterCapabilities _capabilities;

  PrinterConnectionState _connectionState =
      PrinterConnectionState.disconnected;
  String? _lastError;
  List<int> _lastWrittenBytes = const [];
  int _writeCount = 0;

  @override
  PrinterTransportKind get transport => PrinterTransportKind.usb;

  @override
  PrinterConnectionState get connectionState => _connectionState;

  @override
  PrinterCapabilities get capabilities => _capabilities;

  /// Platform USB device id (may match [id]).
  String get platformDeviceId => _platformDeviceId;

  String? get lastError => _lastError;

  List<int> get lastWrittenBytes => _lastWrittenBytes;

  int get writeCount => _writeCount;

  @override
  Future<void> connect() async {
    if (_connectionState == PrinterConnectionState.connected) return;
    _connectionState = PrinterConnectionState.connecting;
    _lastError = null;
    try {
      if (!await _port.isSupported()) {
        throw StateError('USB printing is not supported on this platform');
      }
      final permitted = await _port.requestPermission(_platformDeviceId);
      if (!permitted) {
        throw StateError('USB permission denied for $_platformDeviceId');
      }
      await _port.open(_platformDeviceId);
      _connectionState = PrinterConnectionState.connected;
    } catch (e) {
      _connectionState = PrinterConnectionState.error;
      _lastError = e.toString();
      rethrow;
    }
  }

  @override
  Future<void> disconnect() async {
    if (_connectionState == PrinterConnectionState.disconnected) return;
    _connectionState = PrinterConnectionState.disconnecting;
    try {
      await _port.close(_platformDeviceId);
    } finally {
      _connectionState = PrinterConnectionState.disconnected;
    }
  }

  @override
  Future<PrinterWriteResult> write(List<int> bytes) async {
    if (_connectionState != PrinterConnectionState.connected) {
      return PrinterWriteResult(
        accepted: false,
        byteCount: 0,
        wasStub: false,
        message: 'Not connected (${_connectionState.label})',
      );
    }
    try {
      final payload =
          bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
      final written = await _port.write(_platformDeviceId, payload);
      if (written <= 0) {
        _lastError = 'USB write returned $written bytes';
        return PrinterWriteResult(
          accepted: false,
          byteCount: 0,
          wasStub: false,
          message: _lastError,
        );
      }
      _lastWrittenBytes = List<int>.unmodifiable(bytes);
      _writeCount++;
      _lastError = null;
      return PrinterWriteResult(
        accepted: true,
        byteCount: written,
        wasStub: false,
        message: 'Delivered $written ESC/POS bytes over USB',
      );
    } catch (e) {
      _lastError = e.toString();
      return PrinterWriteResult(
        accepted: false,
        byteCount: 0,
        wasStub: false,
        message: _lastError,
      );
    }
  }

  @override
  Future<PrinterStatus> probeStatus() async {
    if (!await _port.isSupported()) return PrinterStatus.offline;
    final devices = await _port.listDevices();
    final present = devices.any((d) => d.deviceId == _platformDeviceId);
    if (!present) return PrinterStatus.offline;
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
