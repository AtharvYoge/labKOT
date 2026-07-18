import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../models/order_item.dart';
import '../../models/order_status.dart';
import 'network_debug_log.dart';
import 'network_sync_status.dart';
import 'order_backend.dart';
import 'restaurant_state_snapshot.dart';
import 'server_config.dart';
import 'state_json_codec.dart';

/// HTTP client — waiter and kitchen apps talk to the billing master server.
class RemoteNetworkBackend implements OrderBackend {
  RemoteNetworkBackend({String? host, int? port})
      : _host = host ?? ServerConfig.host,
        _port = port ?? ServerConfig.port;

  final String _host;
  final int _port;

  static const _timeout = Duration(seconds: 8);

  Uri _uri(String path) => Uri.http('$_host:$_port', path);

  @override
  Future<void> initialize({bool resetOnStart = false}) async {
    NetworkDebugLog.client(
      'Remote backend ready (target $_host:$_port, no local DB)',
    );
  }

  @override
  Future<RestaurantStateSnapshot> fetchState() async {
    final uri = _uri('/api/state');
    NetworkDebugLog.client('GET $uri');
    if (NetworkSyncStatus.instance.httpStatus != HttpConnectionStatus.connected) {
      NetworkSyncStatus.instance.setHttpConnecting();
    }

    try {
      final response = await http.get(uri).timeout(_timeout);
      if (response.statusCode != 200) {
        final msg = 'Invalid state response: HTTP ${response.statusCode}';
        NetworkDebugLog.error(msg, error: response.body);
        NetworkSyncStatus.instance.markHttpFailure(msg);
        throw Exception(msg);
      }

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final snapshot = StateJsonCodec.decodeSnapshot(json);
      NetworkDebugLog.client(
        'State fetched: ${snapshot.orders.length} orders, '
        '${snapshot.tables.length} tables',
      );
      NetworkSyncStatus.instance.markHttpSuccess();
      return snapshot;
    } on TimeoutException catch (e, st) {
      const msg = 'Connection timeout fetching state';
      NetworkDebugLog.error(msg, error: e, stackTrace: st);
      NetworkSyncStatus.instance.markHttpFailure(msg);
      rethrow;
    } catch (e, st) {
      NetworkDebugLog.error('Failed to fetch state', error: e, stackTrace: st);
      NetworkSyncStatus.instance.markHttpFailure(e.toString());
      rethrow;
    }
  }

  @override
  Future<void> addOrder({
    required int tableNumber,
    required List<OrderItem> items,
    String? notes,
  }) async {
    final uri = _uri('/api/orders');
    NetworkDebugLog.client('POST $uri (table $tableNumber, ${items.length} items)');

    try {
      final body = jsonEncode({
        'tableNumber': tableNumber,
        'items': items.map(StateJsonCodec.encodeOrderItem).toList(),
        'notes': notes,
      });
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: body,
          )
          .timeout(_timeout);

      if (response.statusCode != 200) {
        final msg = 'addOrder failed: HTTP ${response.statusCode}';
        NetworkDebugLog.error(msg, error: response.body);
        throw Exception(msg);
      }
      NetworkDebugLog.client('Order created on server for table $tableNumber');
    } on TimeoutException catch (e, st) {
      NetworkDebugLog.error('addOrder timeout', error: e, stackTrace: st);
      rethrow;
    }
  }

  @override
  Future<void> updateKitchenStatus(String orderId, OrderStatus status) async {
    final uri = _uri('/api/orders/$orderId/status');
    NetworkDebugLog.client('PATCH $uri -> ${status.name}');

    try {
      final response = await http
          .patch(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'status': status.name}),
          )
          .timeout(_timeout);

      if (response.statusCode != 200) {
        final msg = 'updateKitchenStatus failed: HTTP ${response.statusCode}';
        NetworkDebugLog.error(msg, error: response.body);
        throw Exception(msg);
      }
      NetworkDebugLog.client('Kitchen status updated: $orderId -> ${status.name}');
    } on TimeoutException catch (e, st) {
      NetworkDebugLog.error('updateKitchenStatus timeout', error: e, stackTrace: st);
      rethrow;
    }
  }

  @override
  Future<void> markFoodDelivered(int tableNumber) async {
    final uri = _uri('/api/tables/$tableNumber/food-delivered');
    NetworkDebugLog.client('POST $uri');

    try {
      final response = await http.post(uri).timeout(_timeout);
      if (response.statusCode != 200) {
        final msg = 'markFoodDelivered failed: HTTP ${response.statusCode}';
        NetworkDebugLog.error(msg, error: response.body);
        throw Exception(msg);
      }
    } on TimeoutException catch (e, st) {
      NetworkDebugLog.error('markFoodDelivered timeout', error: e, stackTrace: st);
      rethrow;
    }
  }

  @override
  Future<void> markBillRequested(int tableNumber) async {
    final uri = _uri('/api/tables/$tableNumber/bill-requested');
    NetworkDebugLog.client('POST $uri');

    try {
      final response = await http.post(uri).timeout(_timeout);
      if (response.statusCode != 200) {
        final msg = 'markBillRequested failed: HTTP ${response.statusCode}';
        NetworkDebugLog.error(msg, error: response.body);
        throw Exception(msg);
      }
    } on TimeoutException catch (e, st) {
      NetworkDebugLog.error('markBillRequested timeout', error: e, stackTrace: st);
      rethrow;
    }
  }

  @override
  Future<void> completePayment(
    int tableNumber, {
    String paymentMethod = 'cash',
  }) async {
    final uri = _uri('/api/tables/$tableNumber/complete-payment');
    NetworkDebugLog.client('POST $uri (payment: $paymentMethod)');

    try {
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'paymentMethod': paymentMethod}),
          )
          .timeout(_timeout);

      if (response.statusCode != 200) {
        final msg = 'completePayment failed: HTTP ${response.statusCode}';
        NetworkDebugLog.error(msg, error: response.body);
        throw Exception(msg);
      }
    } on TimeoutException catch (e, st) {
      NetworkDebugLog.error('completePayment timeout', error: e, stackTrace: st);
      rethrow;
    }
  }

  @override
  Future<void> dispose() async {}
}
