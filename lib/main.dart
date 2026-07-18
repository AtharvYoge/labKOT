import 'package:flutter/material.dart';

import 'app.dart';

/// App entry point. Keep this file small — setup lives in [WaiterApp].
///
/// LAN setup (see lib/services/network/LAN_SETUP.md):
/// - Same emulator/device as billing: default [ServerDeploymentMode.sameDevice]
/// - Emulator → billing on Mac/PC host: [ServerConfig.configureAndroidEmulatorToHost]
/// - Real tablets on Wi‑Fi: [ServerConfig.configureRestaurantLan('192.168.1.23')]
void main() {
  // ServerConfig.configureRestaurantLan('192.168.1.23');
  // ServerConfig.configureAndroidEmulatorToHost();
  runApp(const WaiterApp());
}
