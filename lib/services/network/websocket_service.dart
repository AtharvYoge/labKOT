import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'network_debug_log.dart';
import 'network_sync_status.dart';

/// Broadcast hub for connected waiter/kitchen clients (master node).
class WebSocketService {
  WebSocketService._();
  static final WebSocketService instance = WebSocketService._();

  final Set<WebSocket> _clients = {};
  Timer? _keepAliveTimer;

  static const String stateUpdatedEvent = 'state_updated';
  static const String pingEvent = 'ping';

  int get clientCount => _clients.length;

  void startKeepAlive() {
    _keepAliveTimer?.cancel();
    _keepAliveTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (_clients.isEmpty) return;
      final ping = jsonEncode({'event': pingEvent});
      for (final client in List<WebSocket>.from(_clients)) {
        try {
          client.add(ping);
        } catch (_) {
          _clients.remove(client);
        }
      }
    });
  }

  void stopKeepAlive() {
    _keepAliveTimer?.cancel();
    _keepAliveTimer = null;
  }

  void addClient(WebSocket socket) {
    _clients.add(socket);
    final count = _clients.length;
    NetworkDebugLog.ws('Client connected (total: $count)');
    NetworkSyncStatus.instance.setWebsocketClientCount(count);

    socket.done.whenComplete(() {
      _clients.remove(socket);
      final remaining = _clients.length;
      NetworkDebugLog.ws('Client disconnected (remaining: $remaining)');
      NetworkSyncStatus.instance.setWebsocketClientCount(remaining);
    });
  }

  /// Pushes [state_updated] to every subscribed waiter/kitchen client.
  void broadcastStateUpdated({String reason = 'state_changed'}) {
    final message = jsonEncode({
      'event': stateUpdatedEvent,
      'reason': reason,
      'at': DateTime.now().millisecondsSinceEpoch,
    });
    final recipients = _clients.length;
    NetworkDebugLog.ws(
      'Broadcasting $stateUpdatedEvent ($reason) → $recipients client(s)',
    );

    if (recipients == 0) {
      NetworkDebugLog.ws(
        'No WebSocket clients connected — kitchen/waiter may miss live update',
      );
    }

    for (final client in List<WebSocket>.from(_clients)) {
      try {
        client.add(message);
      } catch (e, st) {
        NetworkDebugLog.error(
          'Failed to send WebSocket broadcast',
          error: e,
          stackTrace: st,
        );
        _clients.remove(client);
      }
    }
    NetworkSyncStatus.instance.setWebsocketClientCount(_clients.length);
  }

  Future<void> closeAll() async {
    stopKeepAlive();
    NetworkDebugLog.ws('Closing all WebSocket clients (${_clients.length})');
    for (final client in List<WebSocket>.from(_clients)) {
      await client.close();
    }
    _clients.clear();
    NetworkSyncStatus.instance.setWebsocketClientCount(0);
  }
}
