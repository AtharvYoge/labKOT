import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'lan_printer_port.dart';

/// dart:io TCP socket transport for ESC/POS raw printers (port 9100 typical).
class IoTcpLanPrinterPort implements LanPrinterPort {
  final Map<String, Socket> _sockets = {};

  String _key(LanPrinterEndpoint endpoint) => endpoint.label;

  @override
  Future<bool> isSupported() async => true;

  @override
  Future<void> open(
    LanPrinterEndpoint endpoint, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    if (!endpoint.isConfigured) {
      throw StateError('LAN printer host/port is not configured');
    }
    final key = _key(endpoint);
    final existing = _sockets[key];
    if (existing != null) return;

    try {
      final socket = await Socket.connect(
        endpoint.host.trim(),
        endpoint.port,
        timeout: timeout,
      );
      socket.setOption(SocketOption.tcpNoDelay, true);
      _sockets[key] = socket;
    } on SocketException catch (e) {
      throw StateError(
        'LAN connect failed ${endpoint.label}: ${e.message}',
      );
    } on TimeoutException {
      throw StateError('LAN connect timed out for ${endpoint.label}');
    }
  }

  @override
  Future<int> write(
    LanPrinterEndpoint endpoint,
    Uint8List bytes, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final key = _key(endpoint);
    final socket = _sockets[key];
    if (socket == null) {
      throw StateError('LAN socket not open for ${endpoint.label}');
    }
    try {
      socket.add(bytes);
      await socket.flush().timeout(timeout);
      return bytes.length;
    } on TimeoutException {
      await _drop(key);
      throw StateError('LAN write timed out for ${endpoint.label}');
    } on SocketException catch (e) {
      await _drop(key);
      throw StateError('LAN write failed ${endpoint.label}: ${e.message}');
    } on StateError {
      await _drop(key);
      rethrow;
    }
  }

  @override
  Future<void> close(LanPrinterEndpoint endpoint) async {
    await _drop(_key(endpoint));
  }

  @override
  Future<bool> probe(
    LanPrinterEndpoint endpoint, {
    Duration timeout = const Duration(seconds: 2),
  }) async {
    if (!endpoint.isConfigured) return false;
    try {
      final socket = await Socket.connect(
        endpoint.host.trim(),
        endpoint.port,
        timeout: timeout,
      );
      await socket.close();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _drop(String key) async {
    final socket = _sockets.remove(key);
    if (socket == null) return;
    try {
      await socket.close();
    } catch (_) {
      try {
        socket.destroy();
      } catch (_) {}
    }
  }
}

LanPrinterPort createTcpLanPrinterPort() => IoTcpLanPrinterPort();
