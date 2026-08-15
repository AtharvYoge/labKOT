import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'server_config.dart';

/// Persists the waiter/kitchen billing-master endpoint outside SQLite.
///
/// Floor clients have no local operational DB; this file lets a tablet
/// remember the restaurant LAN IP across launches without a rebuild.
class LanEndpointStore {
  LanEndpointStore._();
  static final LanEndpointStore instance = LanEndpointStore._();

  static Directory? _testDirectory;

  @visibleForTesting
  static void overrideDirectoryForTesting(Directory? directory) {
    _testDirectory = directory;
  }

  /// Restores [ServerConfig] from disk. Ignores loopback (Play Store tablets
  /// must never restore 127.0.0.1 from a mistaken tap).
  Future<void> load() async {
    if (kIsWeb) return;
    try {
      final file = await _file();
      if (file == null || !await file.exists()) return;
      final raw = jsonDecode(await file.readAsString());
      if (raw is! Map) return;
      final map = Map<String, dynamic>.from(raw);
      final host = (map['host'] as String?)?.trim() ?? '';
      if (host.isEmpty || _isLoopback(host)) return;
      final portRaw = map['port'];
      final port = portRaw is int
          ? portRaw
          : int.tryParse(portRaw?.toString() ?? '');
      ServerConfig.applyClientEndpoint(
        host: host,
        port: port != null && port > 0 && port <= 65535 ? port : null,
      );
    } catch (_) {
      // Corrupt file — keep defaults; do not block boot.
    }
  }

  Future<void> save() async {
    if (kIsWeb) return;
    if (!ServerConfig.isClientEndpointReady) return;
    if (_isLoopback(ServerConfig.host)) return;
    try {
      final file = await _file();
      if (file == null) return;
      await file.parent.create(recursive: true);
      await file.writeAsString(
        jsonEncode({
          'host': ServerConfig.host,
          'port': ServerConfig.port,
          'mode': ServerConfig.deploymentMode.name,
        }),
      );
    } catch (_) {
      // Persistence failure must never break floor ops.
    }
  }

  Future<void> clear() async {
    ServerConfig.clearClientEndpoint();
    ServerConfig.prepareFloorClient();
    if (kIsWeb) return;
    try {
      final file = await _file();
      if (file != null && await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }

  static bool _isLoopback(String host) {
    final h = host.trim().toLowerCase();
    return h == '127.0.0.1' || h == 'localhost' || h == '::1';
  }

  Future<File?> _file() async {
    if (kIsWeb) return null;
    if (_testDirectory != null) {
      return File(p.join(_testDirectory!.path, 'labkot_lan_endpoint.json'));
    }
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, 'labkot_lan_endpoint.json'));
  }
}
