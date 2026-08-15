import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../logging/counter_file_log.dart';
import 'network_debug_log.dart';
import 'network_sync_status.dart';
import 'server_config.dart';

/// UDP advertisement so waiter/kitchen can find Counter on restaurant Wi‑Fi.
///
/// Does not replace HTTP/WebSocket — only publishes the existing LAN port.
class LanBeacon {
  LanBeacon._();
  static final LanBeacon instance = LanBeacon._();

  static const int port = 8766;
  static const String magic = 'LABKOT';

  RawDatagramSocket? _socket;
  Timer? _timer;

  bool get isRunning => _socket != null;

  /// Payload waiter/kitchen parse: `LABKOT|<httpPort>`.
  static List<int> encodePayload({int? httpPort}) {
    final advertised = httpPort ?? ServerConfig.port;
    return utf8.encode('$magic|$advertised');
  }

  static ({int httpPort})? decodePayload(List<int> bytes) {
    final text = utf8.decode(bytes, allowMalformed: true).trim();
    if (!text.startsWith('$magic|')) return null;
    final parsed = int.tryParse(text.substring(magic.length + 1).trim());
    if (parsed == null || parsed < 1 || parsed > 65535) return null;
    return (httpPort: parsed);
  }

  /// Best-effort /24 broadcast for restaurant Wi‑Fi adapters.
  static String? subnetBroadcast(String ipv4) {
    final parts = ipv4.split('.');
    if (parts.length != 4) return null;
    final octets = parts.map(int.tryParse).toList();
    if (octets.any((o) => o == null || o < 0 || o > 255)) return null;
    if (octets[0] == 127) return null;
    return '${octets[0]}.${octets[1]}.${octets[2]}.255';
  }

  Future<void> start() async {
    if (_socket != null) return;
    try {
      final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      socket.broadcastEnabled = true;
      _socket = socket;
      _timer = Timer.periodic(const Duration(seconds: 2), (_) {
        unawaited(_send());
      });
      unawaited(_send());
      NetworkDebugLog.server('LAN beacon on UDP $port');
      CounterFileLog.info('UDP discovery beacon sending to port $port');
      NetworkSyncStatus.instance.setUdpBeaconAvailable(true);
    } catch (e) {
      NetworkDebugLog.error('LAN beacon failed to start', error: e);
      CounterFileLog.error(
        'UDP discovery unavailable — Waiter/Kitchen can still use manual IP',
        error: e,
      );
      NetworkSyncStatus.instance.setUdpBeaconAvailable(false);
    }
  }

  Future<void> _send() async {
    final socket = _socket;
    if (socket == null) return;
    final payload = encodePayload();
    final destinations = <String>{'255.255.255.255'};
    try {
      for (final iface in await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLinkLocal: false,
      )) {
        for (final addr in iface.addresses) {
          final bcast = subnetBroadcast(addr.address);
          if (bcast != null) destinations.add(bcast);
        }
      }
    } catch (_) {
      // Interface enumeration is optional; global broadcast still goes out.
    }
    for (final dest in destinations) {
      try {
        socket.send(payload, InternetAddress(dest), port);
      } catch (e) {
        NetworkDebugLog.error('LAN beacon send failed ($dest)', error: e);
      }
    }
  }

  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    _socket?.close();
    _socket = null;
    NetworkSyncStatus.instance.setUdpBeaconAvailable(false);
  }
}
