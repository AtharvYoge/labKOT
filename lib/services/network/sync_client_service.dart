import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:web_socket_channel/io.dart';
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
  bool _reconnectEnabled = true;

  static const _connectTimeout = Duration(seconds: 10);

  Future<void> connect() async {
    await disconnect();
    _intentionalDisconnect = false;
    _reconnectEnabled = true;

    final uri = ServerConfig.wsUri();
    NetworkDebugLog.ws('Connect attempt → $uri');
    NetworkSyncStatus.instance.markWebsocketConnecting();

    try {
      // Await real TCP/WebSocket handshake (more reliable than fire-and-forget connect).
      final socket = await WebSocket.connect(uri.toString())
          .timeout(_connectTimeout);
      _channel = IOWebSocketChannel(socket);

      NetworkDebugLog.ws('Connected successfully → $uri');
      NetworkSyncStatus.instance.markWebsocketConnected();

      _subscription = _channel!.stream.listen(
        _onMessage,
        onError: _onError,
        onDone: _onDone,
        cancelOnError: false,
      );
    } on TimeoutException catch (e, st) {
      NetworkDebugLog.error('WebSocket connect timeout', error: e, stackTrace: st);
      NetworkSyncStatus.instance.markWebsocketReconnecting(reason: 'timeout');
      _scheduleReconnect();
    } catch (e, st) {
      NetworkDebugLog.error(
        'WebSocket connection failed',
        error: e,
        stackTrace: st,
      );
      NetworkSyncStatus.instance.markWebsocketReconnecting(reason: e.toString());
      _scheduleReconnect();
    }
  }

  void _onMessage(dynamic data) {
    NetworkDebugLog.client('Received WebSocket message: $data');
    try {
      final json = jsonDecode(data as String) as Map<String, dynamic>;
      final event = json['event'] as String?;

      if (event == WebSocketService.pingEvent) {
        NetworkDebugLog.ws('Keep-alive ping received');
        return;
      }

      if (event == WebSocketService.stateUpdatedEvent) {
        final reason = json['reason'] as String? ?? 'state_updated';
        NetworkDebugLog.client('Received state_updated ($reason)');
        unawaited(_orderService.syncFromServerPush(reason: reason));
        return;
      }

      NetworkDebugLog.client('Unknown WebSocket event: $event');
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
    NetworkSyncStatus.instance.markWebsocketReconnecting(reason: error.toString());
  }

  void _onDone() {
    NetworkDebugLog.ws('Connection closed — scheduling reconnect');
    NetworkSyncStatus.instance.markWebsocketReconnecting(reason: 'closed');
    _channel = null;
    if (!_intentionalDisconnect) {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    NetworkDebugLog.ws('Reconnect in 2s');
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (!_intentionalDisconnect && _reconnectEnabled) {
        unawaited(connect());
      }
    });
  }

  Future<void> disconnect() async {
    _intentionalDisconnect = true;
    _reconnectEnabled = false;
    await _subscription?.cancel();
    _subscription = null;
    try {
      await _channel?.sink.close();
    } catch (e) {
      NetworkDebugLog.error('Error closing WebSocket', error: e);
    }
    _channel = null;
    NetworkSyncStatus.instance.markWebsocketReconnecting(reason: 'client disconnect');
  }

  Future<void> dispose() => disconnect();
}
