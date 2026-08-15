import 'package:flutter/material.dart';

import 'app.dart';
import 'services/network/lan_endpoint_store.dart';
import 'services/network/server_config.dart';

/// App entry point. Keep this file small — setup lives in [WaiterApp].
///
/// Play Store tablets open a Counter connection screen, discover or accept a
/// LAN IP, and persist it. No rebuild or `127.0.0.1` default is required.
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LanEndpointStore.instance.load();
  ServerConfig.prepareFloorClient();
  runApp(const WaiterApp());
}
