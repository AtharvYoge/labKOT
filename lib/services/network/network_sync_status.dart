import 'dart:async';

import 'package:flutter/foundation.dart';

import 'server_config.dart';

/// Stable, user-facing connection state (debounced to avoid flicker).
enum ConnectionHealth { connected, reconnecting, disconnected }

/// Live connection/sync state for developer diagnostics and stable UX.
class NetworkSyncStatus extends ChangeNotifier {
  NetworkSyncStatus._();
  static final NetworkSyncStatus instance = NetworkSyncStatus._();

  static const disconnectGracePeriod = Duration(seconds: 5);

  NetworkRole role = NetworkRole.local;
  String serverHost = ServerConfig.host;
  int serverPort = ServerConfig.port;

  bool serverRunning = false;
  int websocketClientCount = 0;

  HttpConnectionStatus httpStatus = HttpConnectionStatus.unknown;
  WebSocketConnectionStatus websocketStatus = WebSocketConnectionStatus.unknown;

  ConnectionHealth _displayHealth = ConnectionHealth.disconnected;
  Timer? _disconnectDebounceTimer;

  String? lastError;
  String? waitingHint;
  DateTime? lastSyncAt;
  int lastOrderCount = 0;
  int lastTableCount = 0;

  bool waitingForServer = false;
  int connectionAttemptCount = 0;
  List<String> lanBindAddresses = const [];
  String? primaryLanIp;
  bool udpBeaconAvailable = false;
  bool databaseOpen = false;
  String? serverBindError;

  /// Large banner only in debug builds for waiter/kitchen/billing LAN apps.
  bool get showDebugBanner => kDebugMode && role != NetworkRole.local;

  /// Stable health shown in debug UI (debounced).
  ConnectionHealth get connectionHealth => _displayHealth;

  /// True when operational sync is healthy enough for staff workflows.
  bool get isOperational {
    if (role == NetworkRole.master) return serverRunning;
    if (role == NetworkRole.local) return true;
    return _displayHealth != ConnectionHealth.disconnected ||
        lastSyncAt != null;
  }

  /// Backward-compatible — maps to stable health.
  bool get isConnected {
    if (role == NetworkRole.master) return serverRunning;
    return _displayHealth == ConnectionHealth.connected;
  }

  void configure({required NetworkRole role, String? host, int? port}) {
    this.role = role;
    serverHost = host ?? ServerConfig.host;
    serverPort = port ?? ServerConfig.port;
    _recomputeDisplayHealth(immediate: true);
  }

  void setServerRunning(bool running) {
    serverRunning = running;
    if (running) {
      httpStatus = HttpConnectionStatus.connected;
      _displayHealth = ConnectionHealth.connected;
      serverBindError = null;
      _cancelDisconnectDebounce();
    } else {
      lanBindAddresses = const [];
      primaryLanIp = null;
    }
    notifyListeners();
  }

  void markServerBindFailure(String message) {
    serverRunning = false;
    httpStatus = HttpConnectionStatus.error;
    lastError = message;
    serverBindError = message;
    _displayHealth = ConnectionHealth.disconnected;
    notifyListeners();
  }

  void setUdpBeaconAvailable(bool available) {
    udpBeaconAvailable = available;
    notifyListeners();
  }

  void setDatabaseOpen(bool open) {
    databaseOpen = open;
    notifyListeners();
  }

  void setPrimaryLanIp(String? ip) {
    primaryLanIp = ip;
    notifyListeners();
  }

  void setLanBindAddresses(List<String> addresses) {
    lanBindAddresses = List.unmodifiable(addresses);
    notifyListeners();
  }

  void setWebsocketClientCount(int count) {
    websocketClientCount = count;
    notifyListeners();
  }

  void setHttpConnecting() {
    httpStatus = HttpConnectionStatus.connecting;
    _recomputeDisplayHealth();
  }

  void markHttpSuccess() {
    httpStatus = HttpConnectionStatus.connected;
    lastError = null;
    waitingHint = null;
    _cancelDisconnectDebounce();
    _recomputeDisplayHealth(immediate: true);
  }

  void markHttpFailure(String message) {
    httpStatus = HttpConnectionStatus.error;
    lastError = message;
    _recomputeDisplayHealth();
  }

  /// HTTP unavailable during initial connect loop (not yet sustained disconnect).
  ///
  /// Does not overwrite [lastError] so the connection screen can keep the
  /// last real failure (refused / timeout) instead of a generic waiting line.
  void markHttpWaiting(String message) {
    httpStatus = HttpConnectionStatus.connecting;
    waitingHint = message;
    if (waitingForServer) {
      _displayHealth = ConnectionHealth.disconnected;
      notifyListeners();
    } else {
      _recomputeDisplayHealth();
    }
  }

  void markWebsocketConnecting() {
    websocketStatus = WebSocketConnectionStatus.connecting;
    _recomputeDisplayHealth();
  }

  void markWebsocketConnected() {
    websocketStatus = WebSocketConnectionStatus.connected;
    lastError = null;
    _recomputeDisplayHealth(immediate: true);
  }

  /// WS dropped but HTTP may still work — degraded, not disconnected.
  void markWebsocketReconnecting({String? reason}) {
    websocketStatus = WebSocketConnectionStatus.disconnected;
    if (reason != null) {
      NetworkDebugLogInternal.note('WS reconnecting: $reason');
    }
    _recomputeDisplayHealth();
  }

  void markWebsocketDisabled() {
    websocketStatus = WebSocketConnectionStatus.disabled;
    _recomputeDisplayHealth(immediate: true);
  }

  void recordSyncSuccess({required int orderCount, required int tableCount}) {
    lastSyncAt = DateTime.now();
    lastOrderCount = orderCount;
    lastTableCount = tableCount;
    waitingForServer = false;
    markHttpSuccess();
  }

  void setWaitingForServer(bool waiting) {
    waitingForServer = waiting;
    if (waiting) {
      _displayHealth = ConnectionHealth.disconnected;
    } else {
      _recomputeDisplayHealth(immediate: true);
    }
    notifyListeners();
  }

  void recordConnectionAttempt(int attempt) {
    connectionAttemptCount = attempt;
    notifyListeners();
  }

  void reset() {
    _cancelDisconnectDebounce();
    role = NetworkRole.local;
    serverRunning = false;
    websocketClientCount = 0;
    httpStatus = HttpConnectionStatus.unknown;
    websocketStatus = WebSocketConnectionStatus.unknown;
    _displayHealth = ConnectionHealth.disconnected;
    lastError = null;
    waitingHint = null;
    lastSyncAt = null;
    lastOrderCount = 0;
    lastTableCount = 0;
    waitingForServer = false;
    connectionAttemptCount = 0;
    lanBindAddresses = const [];
    primaryLanIp = null;
    udpBeaconAvailable = false;
    databaseOpen = false;
    serverBindError = null;
    notifyListeners();
  }

  bool get _httpHealthy {
    if (httpStatus == HttpConnectionStatus.connected) return true;
    final sync = lastSyncAt;
    if (sync != null) {
      return DateTime.now().difference(sync) < const Duration(seconds: 30);
    }
    return false;
  }

  bool get _wsHealthy {
    return websocketStatus == WebSocketConnectionStatus.connected ||
        websocketStatus == WebSocketConnectionStatus.disabled;
  }

  bool get _wsReconnecting {
    return websocketStatus == WebSocketConnectionStatus.connecting ||
        websocketStatus == WebSocketConnectionStatus.disconnected ||
        websocketStatus == WebSocketConnectionStatus.error;
  }

  ConnectionHealth _computeTargetHealth() {
    if (role == NetworkRole.master) {
      return serverRunning
          ? ConnectionHealth.connected
          : ConnectionHealth.disconnected;
    }
    if (role == NetworkRole.local) {
      return ConnectionHealth.connected;
    }
    if (waitingForServer && !_httpHealthy) {
      return ConnectionHealth.disconnected;
    }
    if (_httpHealthy) {
      if (_wsHealthy) return ConnectionHealth.connected;
      if (_wsReconnecting) return ConnectionHealth.reconnecting;
      return ConnectionHealth.reconnecting;
    }
    return ConnectionHealth.disconnected;
  }

  void _recomputeDisplayHealth({bool immediate = false}) {
    final target = _computeTargetHealth();

    if (target == ConnectionHealth.disconnected) {
      if (immediate || role == NetworkRole.master) {
        _applyDisplayHealth(target);
        return;
      }
      _scheduleDisconnectDebounce();
      return;
    }

    _cancelDisconnectDebounce();
    _applyDisplayHealth(target);
  }

  void _scheduleDisconnectDebounce() {
    if (_disconnectDebounceTimer?.isActive ?? false) return;
    _disconnectDebounceTimer = Timer(disconnectGracePeriod, () {
      if (_computeTargetHealth() == ConnectionHealth.disconnected) {
        _applyDisplayHealth(ConnectionHealth.disconnected);
      }
    });
  }

  void _cancelDisconnectDebounce() {
    _disconnectDebounceTimer?.cancel();
    _disconnectDebounceTimer = null;
  }

  void _applyDisplayHealth(ConnectionHealth health) {
    if (_displayHealth == health) return;
    _displayHealth = health;
    notifyListeners();
  }

  @override
  void dispose() {
    _cancelDisconnectDebounce();
    super.dispose();
  }
}

/// Avoid importing debug log in status file — minimal internal note.
class NetworkDebugLogInternal {
  static void note(String message) {
    if (kDebugMode) {
      debugPrint('[POS-WS] $message');
    }
  }
}

enum NetworkRole { master, client, local }

enum HttpConnectionStatus {
  unknown,
  connecting,
  connected,
  disconnected,
  error,
}

enum WebSocketConnectionStatus {
  unknown,
  connecting,
  connected,
  disconnected,
  error,
  disabled,
}

extension ConnectionHealthX on ConnectionHealth {
  String get label {
    switch (this) {
      case ConnectionHealth.connected:
        return 'CONNECTED';
      case ConnectionHealth.reconnecting:
        return 'SYNCING';
      case ConnectionHealth.disconnected:
        return 'DISCONNECTED';
    }
  }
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
