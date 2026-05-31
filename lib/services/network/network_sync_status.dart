import 'package:flutter/foundation.dart';

import 'server_config.dart';

/// Live connection/sync state for the temporary debug banner.
class NetworkSyncStatus extends ChangeNotifier {
  NetworkSyncStatus._();
  static final NetworkSyncStatus instance = NetworkSyncStatus._();

  NetworkRole role = NetworkRole.local;
  String serverHost = ServerConfig.host;
  int serverPort = ServerConfig.port;

  bool serverRunning = false;
  int websocketClientCount = 0;

  HttpConnectionStatus httpStatus = HttpConnectionStatus.unknown;
  WebSocketConnectionStatus websocketStatus = WebSocketConnectionStatus.unknown;

  String? lastError;
  DateTime? lastSyncAt;
  int lastOrderCount = 0;
  int lastTableCount = 0;

  bool get showBanner => role != NetworkRole.local;

  bool get isConnected {
    if (role == NetworkRole.master) return serverRunning;
    return httpStatus == HttpConnectionStatus.connected &&
        websocketStatus == WebSocketConnectionStatus.connected;
  }

  void configure({
    required NetworkRole role,
    String? host,
    int? port,
  }) {
    this.role = role;
    serverHost = host ?? ServerConfig.host;
    serverPort = port ?? ServerConfig.port;
    notifyListeners();
  }

  void setServerRunning(bool running) {
    serverRunning = running;
    if (running) {
      httpStatus = HttpConnectionStatus.connected;
    }
    notifyListeners();
  }

  void setWebsocketClientCount(int count) {
    websocketClientCount = count;
    notifyListeners();
  }

  void setHttpConnecting() {
    httpStatus = HttpConnectionStatus.connecting;
    lastError = null;
    notifyListeners();
  }

  void setHttpConnected() {
    httpStatus = HttpConnectionStatus.connected;
    lastError = null;
    notifyListeners();
  }

  void setHttpDisconnected([String? reason]) {
    httpStatus = HttpConnectionStatus.disconnected;
    if (reason != null) lastError = reason;
    notifyListeners();
  }

  void setHttpError(String message) {
    httpStatus = HttpConnectionStatus.error;
    lastError = message;
    notifyListeners();
  }

  void setWebsocketConnecting() {
    websocketStatus = WebSocketConnectionStatus.connecting;
    notifyListeners();
  }

  void setWebsocketConnected() {
    websocketStatus = WebSocketConnectionStatus.connected;
    lastError = null;
    notifyListeners();
  }

  void setWebsocketDisconnected([String? reason]) {
    websocketStatus = WebSocketConnectionStatus.disconnected;
    if (reason != null) lastError = reason;
    notifyListeners();
  }

  void setWebsocketError(String message) {
    websocketStatus = WebSocketConnectionStatus.error;
    lastError = message;
    notifyListeners();
  }

  void setWebsocketDisabled() {
    websocketStatus = WebSocketConnectionStatus.disabled;
    notifyListeners();
  }

  void recordSyncSuccess({required int orderCount, required int tableCount}) {
    lastSyncAt = DateTime.now();
    lastOrderCount = orderCount;
    lastTableCount = tableCount;
    notifyListeners();
  }

  void reset() {
    role = NetworkRole.local;
    serverRunning = false;
    websocketClientCount = 0;
    httpStatus = HttpConnectionStatus.unknown;
    websocketStatus = WebSocketConnectionStatus.unknown;
    lastError = null;
    lastSyncAt = null;
    lastOrderCount = 0;
    lastTableCount = 0;
    notifyListeners();
  }
}

enum NetworkRole { master, client, local }

enum HttpConnectionStatus { unknown, connecting, connected, disconnected, error }

enum WebSocketConnectionStatus {
  unknown,
  connecting,
  connected,
  disconnected,
  error,
  disabled,
}

extension HttpConnectionStatusX on HttpConnectionStatus {
  String get label {
    switch (this) {
      case HttpConnectionStatus.unknown:
        return 'HTTP: unknown';
      case HttpConnectionStatus.connecting:
        return 'HTTP: connecting';
      case HttpConnectionStatus.connected:
        return 'HTTP: connected';
      case HttpConnectionStatus.disconnected:
        return 'HTTP: disconnected';
      case HttpConnectionStatus.error:
        return 'HTTP: error';
    }
  }
}

extension WebSocketConnectionStatusX on WebSocketConnectionStatus {
  String get label {
    switch (this) {
      case WebSocketConnectionStatus.unknown:
        return 'WS: unknown';
      case WebSocketConnectionStatus.connecting:
        return 'WS: connecting';
      case WebSocketConnectionStatus.connected:
        return 'WS: connected';
      case WebSocketConnectionStatus.disconnected:
        return 'WS: disconnected';
      case WebSocketConnectionStatus.error:
        return 'WS: error';
      case WebSocketConnectionStatus.disabled:
        return 'WS: n/a';
    }
  }
}
