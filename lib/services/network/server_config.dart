import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

/// How waiter/kitchen clients reach the billing master server.
///
/// See `LAN_SETUP.md` in this folder for the full setup guide.
enum ServerDeploymentMode {
  /// Waiter + billing on the **same phone/emulator** (separate app installs).
  /// Uses `127.0.0.1` — traffic stays on that device.
  sameDevice,

  /// Waiter on Android emulator, billing server on the **development host** (Mac/PC).
  /// Emulator alias to host: `10.0.2.2`.
  androidEmulatorToHost,

  /// Real tablets/phones on restaurant Wi‑Fi — set [lanHost] to billing device IP.
  restaurantLan,
}

/// LAN server settings for the billing master terminal.
class ServerConfig {
  ServerConfig._();

  static const int port = 8765;

  /// Override deployment mode (optional).
  static ServerDeploymentMode? deploymentModeOverride;

  /// Override host directly (highest priority).
  static String? hostOverride;

  /// Billing device IP on restaurant Wi‑Fi (required for [ServerDeploymentMode.restaurantLan]).
  /// Example: `192.168.1.23`
  static String? lanHost;

  /// Active deployment mode.
  static ServerDeploymentMode get deploymentMode {
    if (deploymentModeOverride != null) return deploymentModeOverride!;
    if (!kIsWeb && Platform.isAndroid) {
      // Default: both flavors on one emulator/device → loopback on device.
      return ServerDeploymentMode.sameDevice;
    }
    return ServerDeploymentMode.sameDevice;
  }

  /// Resolved host for HTTP/WebSocket clients.
  static String get host {
    if (hostOverride != null && hostOverride!.isNotEmpty) {
      return hostOverride!;
    }
    switch (deploymentMode) {
      case ServerDeploymentMode.sameDevice:
        return '127.0.0.1';
      case ServerDeploymentMode.androidEmulatorToHost:
        return '10.0.2.2';
      case ServerDeploymentMode.restaurantLan:
        return lanHost ?? '192.168.1.1';
    }
  }

  static Uri get baseUri => Uri.http('$host:$port', '');

  static Uri uri(String path) => baseUri.replace(path: path);

  static Uri wsUri() => Uri.parse('ws://$host:$port/ws');

  /// Both waiter and billing on one emulator/phone (recommended for local dev).
  static void configureSameDevice() {
    deploymentModeOverride = ServerDeploymentMode.sameDevice;
    hostOverride = null;
  }

  /// Waiter on emulator, billing HTTP server running on your computer.
  static void configureAndroidEmulatorToHost() {
    deploymentModeOverride = ServerDeploymentMode.androidEmulatorToHost;
    hostOverride = null;
  }

  /// Production-style: tablets on same Wi‑Fi as billing terminal.
  static void configureRestaurantLan(String billingDeviceIp) {
    deploymentModeOverride = ServerDeploymentMode.restaurantLan;
    lanHost = billingDeviceIp;
    hostOverride = null;
  }

  /// Direct host override (any IP/hostname).
  static void configureHost(String host, {int? portOverride}) {
    hostOverride = host;
    if (portOverride != null) {
      // Port is const today; documented for future extension.
    }
  }

  static String get deploymentDescription {
    switch (deploymentMode) {
      case ServerDeploymentMode.sameDevice:
        return 'same device (127.0.0.1)';
      case ServerDeploymentMode.androidEmulatorToHost:
        return 'emulator → host (10.0.2.2)';
      case ServerDeploymentMode.restaurantLan:
        return 'restaurant LAN ($host)';
    }
  }
}
