import 'package:flutter/material.dart';

import 'kitchen_app.dart';
import 'services/network/lan_endpoint_store.dart';
import 'services/network/server_config.dart';

/// Kitchen app entry point (separate from waiter and billing apps).
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LanEndpointStore.instance.load();
  ServerConfig.prepareFloorClient();
  runApp(const KitchenApp());
}
