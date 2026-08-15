import 'dart:typed_data';

/// Endpoint for a LAN ESC/POS printer (raw TCP, typically port 9100).
class LanPrinterEndpoint {
  const LanPrinterEndpoint({
    required this.host,
    this.port = LanPrinterEndpoint.defaultPort,
  });

  static const int defaultPort = 9100;

  final String host;
  final int port;

  String get label => '$host:$port';

  bool get isConfigured => host.trim().isNotEmpty && port > 0 && port <= 65535;

  LanPrinterEndpoint copyWith({String? host, int? port}) {
    return LanPrinterEndpoint(
      host: host ?? this.host,
      port: port ?? this.port,
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! LanPrinterEndpoint) return false;
    return other.host == host && other.port == port;
  }

  @override
  int get hashCode => Object.hash(host, port);
}

/// Low-level TCP transport for already-encoded ESC/POS bytes.
abstract class LanPrinterPort {
  Future<bool> isSupported();

  /// Opens a TCP connection to [endpoint] within [timeout].
  Future<void> open(
    LanPrinterEndpoint endpoint, {
    Duration timeout = const Duration(seconds: 5),
  });

  /// Writes raw ESC/POS [bytes]. Returns bytes accepted by the socket.
  Future<int> write(
    LanPrinterEndpoint endpoint,
    Uint8List bytes, {
    Duration timeout = const Duration(seconds: 5),
  });

  Future<void> close(LanPrinterEndpoint endpoint);

  /// Lightweight reachability check (connect + immediate close).
  Future<bool> probe(
    LanPrinterEndpoint endpoint, {
    Duration timeout = const Duration(seconds: 2),
  });
}
