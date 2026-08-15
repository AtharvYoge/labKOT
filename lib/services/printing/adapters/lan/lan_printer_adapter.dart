import 'dart:typed_data';

import '../../../../models/printing/printer_types.dart';
import '../printer_adapter.dart';
import 'lan_printer_port.dart';
import 'tcp_lan_printer_port.dart';

/// Production LAN [PrinterAdapter] — delivers ESC/POS bytes over TCP/IP.
///
/// Default raw port is [LanPrinterEndpoint.defaultPort] (9100). Supports
/// configurable host/port, connect/write timeouts, automatic reconnect on
/// write after a dropped socket, and [probeStatus] via TCP reachability.
class LanPrinterAdapter implements PrinterAdapter {
  LanPrinterAdapter({
    required this.id,
    required this.displayName,
    required String host,
    int port = LanPrinterEndpoint.defaultPort,
    LanPrinterPort? portTransport,
    int charactersPerLine = 42,
    this.connectTimeout = const Duration(seconds: 5),
    this.writeTimeout = const Duration(seconds: 5),
    this.probeTimeout = const Duration(seconds: 2),
    this.maxReconnectAttempts = 1,
  })  : _endpoint = LanPrinterEndpoint(host: host, port: port),
        _port = portTransport ?? defaultTcpLanPrinterPort,
        _capabilities = PrinterCapabilities(
          defaultCharactersPerLine: charactersPerLine,
          supportsQr: true,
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

  final LanPrinterPort _port;
  LanPrinterEndpoint _endpoint;
  final PrinterCapabilities _capabilities;

  /// TCP connect timeout.
  final Duration connectTimeout;

  /// Socket write/flush timeout.
  final Duration writeTimeout;

  /// Reachability probe timeout.
  final Duration probeTimeout;

  /// Extra connect attempts after a failed mid-session write.
  final int maxReconnectAttempts;

  PrinterConnectionState _connectionState =
      PrinterConnectionState.disconnected;
  String? _lastError;
  List<int> _lastWrittenBytes = const [];
  int _writeCount = 0;
  int _reconnectCount = 0;
  int _session = 0;

  @override
  PrinterTransportKind get transport => PrinterTransportKind.lan;

  @override
  PrinterConnectionState get connectionState => _connectionState;

  @override
  PrinterCapabilities get capabilities => _capabilities;

  LanPrinterEndpoint get endpoint => _endpoint;

  String get host => _endpoint.host;

  int get port => _endpoint.port;

  String? get lastError => _lastError;

  List<int> get lastWrittenBytes => _lastWrittenBytes;

  int get writeCount => _writeCount;

  int get reconnectCount => _reconnectCount;

  /// Updates host/port; disconnects if the endpoint changes while connected.
  Future<void> configureEndpoint({
    String? host,
    int? port,
  }) async {
    final next = _endpoint.copyWith(host: host, port: port);
    if (next == _endpoint) return;
    if (_connectionState.isConnected) {
      await disconnect();
    }
    _endpoint = next;
  }

  @override
  Future<void> connect() async {
    if (_connectionState == PrinterConnectionState.connected) return;
    final session = ++_session;
    _connectionState = PrinterConnectionState.connecting;
    _lastError = null;
    try {
      if (!await _port.isSupported()) {
        throw StateError('LAN TCP printing is not supported on this platform');
      }
      if (!_endpoint.isConfigured) {
        throw StateError('LAN printer host/port is not configured');
      }
      await _port.open(_endpoint, timeout: connectTimeout);
      if (session != _session) {
        await _port.close(_endpoint);
        return;
      }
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
      await _port.close(_endpoint);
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
          _endpoint,
          payload,
          timeout: writeTimeout,
        );
        if (written <= 0) {
          _lastError = 'LAN write returned $written bytes';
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
          message: 'Delivered $written ESC/POS bytes to ${_endpoint.label}',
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
        // Dropped socket — reconnect and retry write once (or maxAttempts).
        try {
          if (session != _session) {
            return PrinterWriteResult(
              accepted: false,
              byteCount: 0,
              wasStub: false,
              message: 'Reconnect cancelled',
            );
          }
          await _port.close(_endpoint);
          _connectionState = PrinterConnectionState.connecting;
          await _port.open(_endpoint, timeout: connectTimeout);
          if (session != _session) {
            await _port.close(_endpoint);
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
    if (!_endpoint.isConfigured) return PrinterStatus.unknown;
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
    final ok = await _port.probe(_endpoint, timeout: probeTimeout);
    return ok ? PrinterStatus.ready : PrinterStatus.offline;
  }
}
