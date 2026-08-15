import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/services/auth/auth_session_service.dart';
import 'package:restaurant_pos/services/auth/staff_auth_service.dart';
import 'package:restaurant_pos/services/network/local_server_service.dart';
import 'package:restaurant_pos/services/network/server_config.dart';
import 'package:restaurant_pos/services/network/websocket_service.dart';
import 'package:restaurant_pos/services/order_service.dart';

import 'test_database.dart';

/// In-process billing master + waiter/kitchen clients on loopback HTTP/WS.
///
/// Uses the real [LocalServerService] / [OrderService.client] path — no fake
/// backend. ConfigurationService remains the process singleton (same as a
/// single OS process); operational orders stay per [OrderService] instance.
class LanHarness {
  late int port;
  late OrderService master;
  final List<OrderService> _clients = [];

  Future<void> startMaster() async {
    final probe = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    port = probe.port;
    await probe.close();
    ServerConfig.configureHost('127.0.0.1', portOverride: port);

    master = OrderService.master(resetOnStart: true);
    await master.initialized.timeout(const Duration(seconds: 15));
    expect(LocalServerService.instance.isRunning, isTrue);
  }

  Future<OrderService> startClient({bool syncConfiguration = true}) async {
    final client = OrderService.client(
      host: '127.0.0.1',
      port: port,
      syncConfiguration: syncConfiguration,
    );
    _clients.add(client);
    await client.initialized.timeout(const Duration(seconds: 20));
    expect(client.tables, isNotEmpty);
    return client;
  }

  Uri uri(String path) => Uri.parse('http://127.0.0.1:$port$path');

  Future<void> restartServer() async {
    await LocalServerService.instance.stop();
    await LocalServerService.instance.start(master);
    expect(LocalServerService.instance.isRunning, isTrue);
  }

  Future<void> dispose() async {
    for (final client in _clients) {
      client.dispose();
    }
    _clients.clear();
    master.dispose();
    await LocalServerService.instance.stop();
    WebSocketService.instance.resetForTesting();
    ServerConfig.resetOverridesForTesting();
    AuthSessionService.instance.resetForTesting();
    await StaffAuthService.instance.resetForTesting();
  }
}

Future<LanHarness> bootLanHarness() async {
  await resetTestDatabase();
  resetHardwareSingletonsForTesting();
  AuthSessionService.instance.resetForTesting();
  await StaffAuthService.instance.resetForTesting();
  await LocalServerService.instance.stop();
  ServerConfig.resetOverridesForTesting();
  final harness = LanHarness();
  await harness.startMaster();
  return harness;
}
