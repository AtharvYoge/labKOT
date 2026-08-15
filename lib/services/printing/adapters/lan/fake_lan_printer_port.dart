import 'dart:typed_data';

import 'lan_printer_port.dart';

/// In-memory LAN port for unit tests — no real sockets.
class FakeLanPrinterPort implements LanPrinterPort {
  FakeLanPrinterPort({
    this.supported = true,
    this.reachable = true,
    this.failNextWrite = false,
    this.failOpen = false,
    this.openDelay = Duration.zero,
  });

  bool supported;
  bool reachable;
  bool failNextWrite;
  bool failOpen;
  Duration openDelay;

  final Set<String> openEndpoints = {};
  final Map<String, List<int>> writtenByEndpoint = {};
  int writeCount = 0;
  int openCount = 0;
  int closeCount = 0;
  int probeCount = 0;

  String _key(LanPrinterEndpoint endpoint) => endpoint.label;

  @override
  Future<bool> isSupported() async => supported;

  @override
  Future<void> open(
    LanPrinterEndpoint endpoint, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    if (!supported) {
      throw StateError('LAN TCP printing is not supported on this platform');
    }
    if (!endpoint.isConfigured) {
      throw StateError('LAN printer host/port is not configured');
    }
    if (openDelay > Duration.zero) {
      await Future<void>.delayed(openDelay);
    }
    if (failOpen || !reachable) {
      throw StateError('Fake LAN open failed for ${endpoint.label}');
    }
    openCount++;
    openEndpoints.add(_key(endpoint));
  }

  @override
  Future<int> write(
    LanPrinterEndpoint endpoint,
    Uint8List bytes, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final key = _key(endpoint);
    if (!openEndpoints.contains(key)) {
      throw StateError('LAN socket not open for ${endpoint.label}');
    }
    if (failNextWrite) {
      failNextWrite = false;
      openEndpoints.remove(key);
      throw StateError('Fake LAN write rejected');
    }
    writtenByEndpoint.putIfAbsent(key, () => []).addAll(bytes);
    writeCount++;
    return bytes.length;
  }

  @override
  Future<void> close(LanPrinterEndpoint endpoint) async {
    closeCount++;
    openEndpoints.remove(_key(endpoint));
  }

  @override
  Future<bool> probe(
    LanPrinterEndpoint endpoint, {
    Duration timeout = const Duration(seconds: 2),
  }) async {
    probeCount++;
    if (!supported || !endpoint.isConfigured) return false;
    return reachable;
  }

  /// Simulates a dropped connection mid-session (for reconnect tests).
  void drop(LanPrinterEndpoint endpoint) {
    openEndpoints.remove(_key(endpoint));
  }
}
