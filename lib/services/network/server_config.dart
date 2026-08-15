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

  static const int defaultPort = 8765;

  /// Active listen/connect port (overridable via [configureHost]).
  static int get port => _portOverride ?? defaultPort;
  static int? _portOverride;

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
        final lan = lanHost?.trim() ?? '';
        return lan;
    }
  }

  static bool get isLoopbackHost {
    final h = host.trim().toLowerCase();
    return h == '127.0.0.1' || h == 'localhost' || h == '::1';
  }

  /// True when waiter/kitchen have a real Counter address to dial.
  ///
  /// Fresh Play Store installs have no override and must not silently
  /// hammer [127.0.0.1].
  static bool get isClientEndpointReady {
    if (host.trim().isEmpty) return false;
    if (hostOverride == null &&
        lanHost == null &&
        deploymentModeOverride == null) {
      return false;
    }
    if (!kDebugMode && isLoopbackHost) return false;
    return true;
  }

  /// Floor apps: wait for a LAN Counter IP unless one was already persisted.
  static void prepareFloorClient() {
    if (isClientEndpointReady) return;
    deploymentModeOverride = ServerDeploymentMode.restaurantLan;
    hostOverride = null;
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
  static void configureRestaurantLan(String billingDeviceIp, {int? port}) {
    deploymentModeOverride = ServerDeploymentMode.restaurantLan;
    lanHost = billingDeviceIp.trim();
    hostOverride = null;
    if (port != null) _portOverride = port;
  }

  /// Apply a waiter/kitchen endpoint typed on the device (or restored from disk).
  static void applyClientEndpoint({required String host, int? port}) {
    final trimmed = host.trim();
    if (trimmed.isEmpty) return;
    if (trimmed == '127.0.0.1' || trimmed.toLowerCase() == 'localhost') {
      configureSameDevice();
    } else if (trimmed == '10.0.2.2') {
      configureAndroidEmulatorToHost();
    } else {
      configureRestaurantLan(trimmed);
    }
    if (port != null) _portOverride = port;
  }

  /// Direct host override (any IP/hostname).
  static void configureHost(String host, {int? portOverride}) {
    hostOverride = host;
    if (portOverride != null) {
      _portOverride = portOverride;
    }
  }

  /// Clears host/port overrides (tests / switching Counter).
  static void clearClientEndpoint() {
    hostOverride = null;
    lanHost = null;
    deploymentModeOverride = null;
    _portOverride = null;
  }

  @visibleForTesting
  static void resetOverridesForTesting() {
    clearClientEndpoint();
  }

  static String get deploymentDescription {
    switch (deploymentMode) {
      case ServerDeploymentMode.sameDevice:
        return 'same device (127.0.0.1)';
      case ServerDeploymentMode.androidEmulatorToHost:
        return 'emulator → host (10.0.2.2)';
      case ServerDeploymentMode.restaurantLan:
        final h = host;
        return h.isEmpty
            ? 'waiting for Counter IP'
            : 'restaurant LAN ($h)';
    }
  }
}
