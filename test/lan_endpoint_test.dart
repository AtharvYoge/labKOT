import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/services/network/connection_error_text.dart';
import 'package:restaurant_pos/services/network/lan_beacon.dart';
import 'package:restaurant_pos/services/network/lan_endpoint_store.dart';
import 'package:restaurant_pos/services/network/remote_network_backend.dart';
import 'package:restaurant_pos/services/network/server_config.dart';

void main() {
  tearDown(() {
    ServerConfig.resetOverridesForTesting();
    LanEndpointStore.overrideDirectoryForTesting(null);
  });

  test('fresh floor client is not ready and does not dial loopback', () {
    ServerConfig.resetOverridesForTesting();
    expect(ServerConfig.isClientEndpointReady, isFalse);
    ServerConfig.prepareFloorClient();
    expect(ServerConfig.deploymentMode, ServerDeploymentMode.restaurantLan);
    expect(ServerConfig.host, isEmpty);
    expect(ServerConfig.isClientEndpointReady, isFalse);
    expect(
      ServerConfig.deploymentDescription,
      contains('waiting for Counter IP'),
    );
  });

  test('applyClientEndpoint maps LAN IPs without a rebuild', () {
    ServerConfig.applyClientEndpoint(host: '192.168.1.40', port: 8765);
    expect(ServerConfig.deploymentMode, ServerDeploymentMode.restaurantLan);
    expect(ServerConfig.host, '192.168.1.40');
    expect(ServerConfig.port, 8765);
    expect(ServerConfig.isClientEndpointReady, isTrue);
  });

  test('RemoteNetworkBackend follows ServerConfig when host is not pinned', () {
    final live = RemoteNetworkBackend();
    ServerConfig.configureHost('10.9.8.7', portOverride: 9001);
    expect(live.resolvedHost, '10.9.8.7');
    expect(live.resolvedPort, 9001);
    expect(live.hasPinnedHost, isFalse);

    final pinned = RemoteNetworkBackend(host: '127.0.0.1', port: 1);
    expect(pinned.resolvedHost, '127.0.0.1');
    expect(pinned.resolvedPort, 1);
    expect(pinned.hasPinnedHost, isTrue);
  });

  test('RemoteNetworkBackend refuses an empty Counter address', () async {
    ServerConfig.prepareFloorClient();
    final live = RemoteNetworkBackend();
    expect(live.resolvedHost, isEmpty);
    await expectLater(
      live.fetchState(),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('Counter address is not set'),
        ),
      ),
    );
  });

  test('LanEndpointStore round-trips the last billing IP', () async {
    final dir = await Directory.systemTemp.createTemp('labkot_lan_');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    LanEndpointStore.overrideDirectoryForTesting(dir);

    ServerConfig.applyClientEndpoint(host: '192.168.0.55', port: 8765);
    await LanEndpointStore.instance.save();
    ServerConfig.resetOverridesForTesting();
    expect(ServerConfig.host, '127.0.0.1');

    await LanEndpointStore.instance.load();
    expect(ServerConfig.host, '192.168.0.55');
    expect(ServerConfig.port, 8765);
    expect(ServerConfig.isClientEndpointReady, isTrue);
  });

  test('LanEndpointStore ignores and never persists loopback', () async {
    final dir = await Directory.systemTemp.createTemp('labkot_lan_loop_');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    LanEndpointStore.overrideDirectoryForTesting(dir);

    ServerConfig.applyClientEndpoint(host: '127.0.0.1', port: 8765);
    await LanEndpointStore.instance.save();
    final saved = File('${dir.path}/labkot_lan_endpoint.json');
    expect(await saved.exists(), isFalse);

    await saved.writeAsString(
      jsonEncode({'host': '127.0.0.1', 'port': 8765, 'mode': 'sameDevice'}),
    );
    ServerConfig.resetOverridesForTesting();
    await LanEndpointStore.instance.load();
    expect(ServerConfig.isClientEndpointReady, isFalse);
  });

  test('LanBeacon payload round-trips the HTTP port', () {
    final bytes = LanBeacon.encodePayload(httpPort: 8765);
    expect(LanBeacon.decodePayload(bytes)?.httpPort, 8765);
    expect(LanBeacon.decodePayload('nope'.codeUnits), isNull);
    expect(LanBeacon.subnetBroadcast('192.168.1.23'), '192.168.1.255');
    expect(LanBeacon.subnetBroadcast('127.0.0.1'), isNull);
  });

  test('connection errors stay staff-facing without IPs or socket text', () {
    final refused = friendlyCounterConnectionError(
      raw:
          'SocketException: Connection refused (OS Error: Connection refused, errno = 111)',
      host: '192.168.1.10',
      port: 8765,
    );
    expect(refused, contains('Start LabKOT Counter'));
    expect(refused, isNot(contains('192.168.1.10')));
    expect(refused, isNot(contains('SocketException')));

    final timeout = friendlyCounterConnectionError(
      raw: 'Connection timeout fetching state',
      host: '10.0.0.8',
      port: 8765,
    );
    expect(timeout, contains('restaurant Wi'));
    expect(timeout, isNot(contains('10.0.0.8')));

    final unset = friendlyCounterConnectionError(
      raw: 'Bad state: Counter address is not set',
      host: '',
      port: 8765,
    );
    expect(unset, contains('Find Counter'));
    expect(unset, isNot(contains('Settings')));
  });
}
