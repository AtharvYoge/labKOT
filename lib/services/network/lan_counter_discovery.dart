import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'lan_beacon.dart';
import 'network_debug_log.dart';

class DiscoveredCounter {
  DiscoveredCounter({
    required this.host,
    required this.port,
    required this.lastSeen,
  });

  final String host;
  final int port;
  DateTime lastSeen;

  String get label => '$host:$port';
}

/// Listens for [LanBeacon] UDP adverts from LabKOT Counter.
class LanCounterDiscovery extends ChangeNotifier {
  LanCounterDiscovery._();
  static final LanCounterDiscovery instance = LanCounterDiscovery._();

  final Map<String, DiscoveredCounter> _found = {};
  RawDatagramSocket? _socket;
  bool _scanning = false;

  bool get isScanning => _scanning;
  List<DiscoveredCounter> get counters {
    final list = _found.values.toList()
      ..sort((a, b) => a.host.compareTo(b.host));
    return List.unmodifiable(list);
  }

  Future<void> start() async {
    if (_socket != null) return;
    _scanning = true;
    notifyListeners();
    try {
      RawDatagramSocket socket;
      try {
        socket = await RawDatagramSocket.bind(
          InternetAddress.anyIPv4,
          LanBeacon.port,
          reuseAddress: true,
          reusePort: true,
        );
      } catch (_) {
        socket = await RawDatagramSocket.bind(
          InternetAddress.anyIPv4,
          LanBeacon.port,
          reuseAddress: true,
        );
      }
      socket.broadcastEnabled = true;
      _socket = socket;
      socket.listen(
        (event) {
          if (event != RawSocketEvent.read) return;
          final packet = socket.receive();
          if (packet == null) return;
          _onPacket(packet);
        },
        onError: (Object e) {
          NetworkDebugLog.error('Counter discovery socket error', error: e);
        },
        cancelOnError: false,
      );
    } catch (e) {
      _scanning = false;
      NetworkDebugLog.error('Counter discovery failed to bind', error: e);
      notifyListeners();
    }
  }

  void _onPacket(Datagram packet) {
    final decoded = LanBeacon.decodePayload(packet.data);
    if (decoded == null) return;
    var host = packet.address.address;
    if (host == '0.0.0.0' || host.isEmpty) return;
    final loopback =
        host == '127.0.0.1' ||
        host == '::1' ||
        host.toLowerCase() == 'localhost';
    if (loopback && !kDebugMode) return;
    final key = '$host:${decoded.httpPort}';
    final existing = _found[key];
    if (existing != null) {
      existing.lastSeen = DateTime.now();
      return;
    }
    _found[key] = DiscoveredCounter(
      host: host,
      port: decoded.httpPort,
      lastSeen: DateTime.now(),
    );
    notifyListeners();
  }

  Future<void> stop() async {
    _scanning = false;
    _socket?.close();
    _socket = null;
    notifyListeners();
  }

  void resetForTesting() {
    _found.clear();
    unawaited(stop());
  }
}
