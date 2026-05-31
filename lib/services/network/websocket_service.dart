import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'network_debug_log.dart';
import 'network_sync_status.dart';

/// Broadcast hub for connected waiter/kitchen/billing clients (master node).
class WebSocketService {
  WebSocketService._();
  static final WebSocketService instance = WebSocketService._();

  final Set<WebSocket> _clients = {};
  static const String stateUpdatedEvent = 'state_updated';

  int get clientCount => _clients.length;

  void addClient(WebSocket socket) {
    _clients.add(socket);
    final count = _clients.length;
    NetworkDebugLog.server('WebSocket client connected (total: $count)');
    NetworkSyncStatus.instance.setWebsocketClientCount(count);

    socket.done.whenComplete(() {
      _clients.remove(socket);
      final remaining = _clients.length;
      NetworkDebugLog.server('WebSocket client disconnected (remaining: $remaining)');
      NetworkSyncStatus.instance.setWebsocketClientCount(remaining);
    });
  }

  void broadcastStateUpdated() {
    final message = jsonEncode({'event': stateUpdatedEvent});
    final recipients = _clients.length;
    NetworkDebugLog.server(
      'Broadcasting state_updated to $recipients WebSocket client(s)',
    );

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
    NetworkDebugLog.server('Closing all WebSocket clients (${_clients.length})');
    for (final client in List<WebSocket>.from(_clients)) {
      await client.close();
    }
    _clients.clear();
    NetworkSyncStatus.instance.setWebsocketClientCount(0);
  }
}
