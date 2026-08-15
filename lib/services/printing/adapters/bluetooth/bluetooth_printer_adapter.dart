import 'dart:typed_data';

import '../../../../models/printing/printer_types.dart';
import '../printer_adapter.dart';
import 'bluetooth_printer_port.dart';
import 'platform_bluetooth_printer_port.dart';

/// Production Bluetooth [PrinterAdapter] — ESC/POS over Classic SPP.
///
/// Supports discovery (via [BluetoothPrinterPort.listDevices]), pairing,
/// reconnect after a dropped RFCOMM socket, and raw byte delivery.
class BluetoothPrinterAdapter implements PrinterAdapter {
  BluetoothPrinterAdapter({
    required this.id,
    required this.displayName,
    required String address,
    BluetoothPrinterPort? port,
    int charactersPerLine = 32,
    this.connectTimeout = const Duration(seconds: 8),
    this.writeTimeout = const Duration(seconds: 5),
    this.maxReconnectAttempts = 1,
    this.pairIfNeeded = true,
  })  : _address = _normalizeAddress(address),
        _port = port ?? PlatformBluetoothPrinterPort.instance,
        _capabilities = PrinterCapabilities(
          defaultCharactersPerLine: charactersPerLine,
          supportsQr: false,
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

  final BluetoothPrinterPort _port;
  String _address;
  final PrinterCapabilities _capabilities;

  final Duration connectTimeout;
  final Duration writeTimeout;
  final int maxReconnectAttempts;
  final bool pairIfNeeded;

  PrinterConnectionState _connectionState =
      PrinterConnectionState.disconnected;
  String? _lastError;
  List<int> _lastWrittenBytes = const [];
  int _writeCount = 0;
  int _reconnectCount = 0;
  int _session = 0;
  bool _paired = false;

  @override
  PrinterTransportKind get transport => PrinterTransportKind.bluetooth;

  @override
  PrinterConnectionState get connectionState => _connectionState;

  @override
  PrinterCapabilities get capabilities => _capabilities;

  String get address => _address;

  bool get isAddressConfigured => _address.isNotEmpty;

  bool get isPaired => _paired;

  String? get lastError => _lastError;

  List<int> get lastWrittenBytes => _lastWrittenBytes;

  int get writeCount => _writeCount;

  int get reconnectCount => _reconnectCount;

  /// Updates MAC address; disconnects if changed while connected.
  Future<void> configureAddress(String address) async {
    final next = _normalizeAddress(address);
    if (next == _address) return;
    if (_connectionState.isConnected) {
      await disconnect();
    }
    _address = next;
    _paired = false;
  }

  /// Explicit pairing step (also invoked from [connect] when [pairIfNeeded]).
  Future<bool> pair() async {
    if (!isAddressConfigured) {
      throw StateError('Bluetooth address is not configured');
    }
    if (!await _port.isSupported()) {
      throw StateError('Bluetooth printing is not supported on this platform');
    }
    if (!await _port.ensurePermissions()) {
      throw StateError('Bluetooth permission denied');
    }
    final ok = await _port.pair(_address);
    _paired = ok || await _port.isBonded(_address);
    return _paired;
  }

  @override
  Future<void> connect() async {
    if (_connectionState == PrinterConnectionState.connected) return;
    final session = ++_session;
    _connectionState = PrinterConnectionState.connecting;
    _lastError = null;
    try {
      if (!await _port.isSupported()) {
        throw StateError(
          'Bluetooth printing is not supported on this platform',
        );
      }
      if (!isAddressConfigured) {
        throw StateError('Bluetooth address is not configured');
      }
      if (!await _port.ensurePermissions()) {
        throw StateError('Bluetooth permission denied');
      }
      if (pairIfNeeded && !await _port.isBonded(_address)) {
        final bonded = await pair();
        if (!bonded) {
          throw StateError('Bluetooth pairing failed for $_address');
        }
      }
      await _port.open(_address, timeout: connectTimeout);
      if (session != _session) {
        await _port.close(_address);
        return;
      }
      _paired = true;
      _connectionState = PrinterConnectionState.connected;
    } catch (e) {
      if (session != _session) return;
      _connectionState = PrinterConnectionState.error;
      _lastError = e.toString();
      rethrow;
    }
  }

  @override
  Future<void> disconnect() async {
    _session++;
    if (_connectionState == PrinterConnectionState.disconnected) return;
    _connectionState = PrinterConnectionState.disconnecting;
    try {
      await _port.close(_address);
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

    final payload = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
    final session = _session;
    var attempts = 0;
    while (true) {
      attempts++;
      try {
        final written = await _port.write(
          _address,
          payload,
          timeout: writeTimeout,
        );
        if (written <= 0) {
          _lastError = 'Bluetooth write returned $written bytes';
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
          message: 'Delivered $written ESC/POS bytes over Bluetooth $_address',
        );
      } catch (e) {
        _lastError = e.toString();
        if (attempts > maxReconnectAttempts || session != _session) {
          if (session != _session) {
            return PrinterWriteResult(
              accepted: false,
              byteCount: 0,
              wasStub: false,
              message: 'Reconnect cancelled',
            );
          }
          _connectionState = PrinterConnectionState.error;
          return PrinterWriteResult(
            accepted: false,
            byteCount: 0,
            wasStub: false,
            message: _lastError,
          );
        }
        try {
          if (session != _session) {
            return PrinterWriteResult(
              accepted: false,
              byteCount: 0,
              wasStub: false,
              message: 'Reconnect cancelled',
            );
          }
          await _port.close(_address);
          _connectionState = PrinterConnectionState.connecting;
          await _port.open(_address, timeout: connectTimeout);
          if (session != _session) {
            await _port.close(_address);
            return PrinterWriteResult(
              accepted: false,
              byteCount: 0,
              wasStub: false,
              message: 'Reconnect cancelled',
            );
          }
          _connectionState = PrinterConnectionState.connected;
          _reconnectCount++;
        } catch (reconnectError) {
          if (session != _session) {
            return PrinterWriteResult(
              accepted: false,
              byteCount: 0,
              wasStub: false,
              message: 'Reconnect cancelled',
            );
          }
          _connectionState = PrinterConnectionState.error;
          _lastError = reconnectError.toString();
          return PrinterWriteResult(
            accepted: false,
            byteCount: 0,
            wasStub: false,
            message: _lastError,
          );
        }
      }
    }
  }

  @override
  Future<PrinterStatus> probeStatus() async {
    if (!await _port.isSupported()) return PrinterStatus.offline;
    if (!isAddressConfigured) return PrinterStatus.unknown;
    if (_connectionState == PrinterConnectionState.connecting ||
        _connectionState == PrinterConnectionState.disconnecting) {
      return PrinterStatus.busy;
    }
    if (_connectionState == PrinterConnectionState.error) {
      return PrinterStatus.error;
    }
    if (_connectionState == PrinterConnectionState.connected) {
      return PrinterStatus.ready;
    }
    final bonded = await _port.isBonded(_address);
    return bonded ? PrinterStatus.ready : PrinterStatus.unknown;
  }

  /// Parses `bt-AA:BB:…` device ids used by [BluetoothPrinterDeviceInfo].
  static String? addressFromDeviceId(String id) {
    final trimmed = id.trim();
    if (trimmed.length <= 3) return null;
    if (!trimmed.toLowerCase().startsWith('bt-')) return null;
    final address = trimmed.substring(3).trim();
    return address.isEmpty ? null : _normalizeAddress(address);
  }

  static String _normalizeAddress(String raw) {
    return raw.trim().toUpperCase();
  }
}
