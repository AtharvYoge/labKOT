import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../order_service.dart';
import 'network_debug_log.dart';
import 'network_sync_status.dart';
import 'server_config.dart';
import 'websocket_service.dart';

/// Subscribes to master push events and refreshes [OrderService] instantly.
class SyncClientService {
  SyncClientService(this._orderService);

  final OrderService _orderService;
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  bool _intentionalDisconnect = false;

  Future<void> connect() async {
    await disconnect();
    _intentionalDisconnect = false;

    final uri = ServerConfig.wsUri();
    NetworkDebugLog.client('WebSocket connect attempt: $uri');
    NetworkSyncStatus.instance.setWebsocketConnecting();

    try {
      _channel = WebSocketChannel.connect(uri);
      NetworkDebugLog.client('WebSocket channel opened: $uri');
      NetworkSyncStatus.instance.setWebsocketConnected();

      _subscription = _channel!.stream.listen(
        _onMessage,
        onError: _onError,
        onDone: _onDone,
        cancelOnError: false,
      );
    } catch (e, st) {
      NetworkDebugLog.error(
        'WebSocket connection failed',
        error: e,
        stackTrace: st,
      );
      NetworkSyncStatus.instance.setWebsocketError(e.toString());
      _scheduleReconnect();
    }
  }

  void _onMessage(dynamic data) {
    NetworkDebugLog.client('WebSocket event received: $data');
    try {
      final json = jsonDecode(data as String) as Map<String, dynamic>;
      if (json['event'] == WebSocketService.stateUpdatedEvent) {
        NetworkDebugLog.sync('state_updated received — reloading from server');
        unawaited(_orderService.reloadFromBackend());
      } else {
        NetworkDebugLog.client('Unknown WebSocket event: ${json['event']}');
      }
    } catch (e, st) {
      NetworkDebugLog.error(
        'Invalid WebSocket payload',
        error: e,
        stackTrace: st,
      );
    }
  }

  void _onError(Object error) {
    NetworkDebugLog.error('WebSocket stream error', error: error);
    NetworkSyncStatus.instance.setWebsocketError(error.toString());
  }

  void _onDone() {
    NetworkDebugLog.client('WebSocket disconnected');
    NetworkSyncStatus.instance.setWebsocketDisconnected('Connection closed');
    if (!_intentionalDisconnect) {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    NetworkDebugLog.client('WebSocket reconnect scheduled in 2s');
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (!_intentionalDisconnect && _channel != null) {
        unawaited(connect());
      }
    });
  }

  Future<void> disconnect() async {
    _intentionalDisconnect = true;
    await _subscription?.cancel();
    _subscription = null;
    try {
      await _channel?.sink.close();
    } catch (e) {
      NetworkDebugLog.error('Error closing WebSocket', error: e);
    }
    _channel = null;
    NetworkSyncStatus.instance.setWebsocketDisconnected('Disconnected by client');
  }

  Future<void> dispose() => disconnect();
}
