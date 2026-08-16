import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../models/auth/staff_user.dart';
import '../../models/order_item.dart';
import '../../models/order_status.dart';
import '../auth/auth_session_service.dart';
import 'network_debug_log.dart';
import 'network_sync_status.dart';
import 'order_backend.dart';
import 'restaurant_state_snapshot.dart';
import 'server_config.dart';
import 'state_json_codec.dart';

/// HTTP client — waiter and kitchen apps talk to the billing master server.
class RemoteNetworkBackend implements OrderBackend {
  RemoteNetworkBackend({String? host, int? port})
    : _hostOverride = host,
      _portOverride = port;

  final String? _hostOverride;
  final int? _portOverride;

  static const _timeout = Duration(seconds: 8);

  /// Explicit constructor host, otherwise live [ServerConfig] (pilot LAN retarget).
  String get resolvedHost => _hostOverride ?? ServerConfig.host;
  int get resolvedPort => _portOverride ?? ServerConfig.port;

  /// True when this instance was constructed with a concrete host (tests / pin).
  bool get hasPinnedHost =>
      _hostOverride != null && _hostOverride.trim().isNotEmpty;

  Uri _uri(String path) {
    final host = resolvedHost.trim();
    if (host.isEmpty) {
      throw StateError('Counter address is not set');
    }
    return Uri.http('$host:$resolvedPort', path);
  }

  Map<String, String> _headers({bool json = false}) {
    final headers = <String, String>{};
    if (json) headers['Content-Type'] = 'application/json';
    final token = AuthSessionService.instance.bearerToken;
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  /// PIN login against master `/api/auth/login`.
  Future<StaffSession> loginWithPin({
    required String pin,
    String? deviceLabel,
    String? appFlavor,
  }) async {
    final uri = _uri('/api/auth/login');
    final response = await http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'pin': pin,
            'deviceLabel': ?deviceLabel,
            'appFlavor': ?appFlavor,
          }),
        )
        .timeout(_timeout);
    if (response.statusCode != 200) {
      throw StateError('Login failed: HTTP ${response.statusCode}');
    }
    final session = StaffSession.fromPublicJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
    AuthSessionService.instance.setSession(session);
    return session;
  }

  @override
  Future<void> initialize({bool resetOnStart = false}) async {
    NetworkDebugLog.client(
      'Remote backend ready (target $resolvedHost:$resolvedPort, no local DB)',
    );
  }

  @override
  Future<RestaurantStateSnapshot> fetchState() async {
    if (resolvedHost.trim().isEmpty) {
      throw StateError('Counter address is not set');
    }
    final uri = _uri('/api/state');
    NetworkDebugLog.client('GET $uri');
    if (NetworkSyncStatus.instance.httpStatus !=
        HttpConnectionStatus.connected) {
      NetworkSyncStatus.instance.setHttpConnecting();
    }

    try {
      final response = await http
          .get(uri, headers: _headers())
          .timeout(_timeout);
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
    NetworkDebugLog.client(
      'POST $uri (table $tableNumber, ${items.length} items)',
    );

    try {
      final body = jsonEncode({
        'tableNumber': tableNumber,
        'items': items.map(StateJsonCodec.encodeOrderItem).toList(),
        'notes': notes,
      });
      final response = await http
          .post(uri, headers: _headers(json: true), body: body)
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
            headers: _headers(json: true),
            body: jsonEncode({'status': status.name}),
          )
          .timeout(_timeout);

      if (response.statusCode != 200) {
        final msg = 'updateKitchenStatus failed: HTTP ${response.statusCode}';
        NetworkDebugLog.error(msg, error: response.body);
        throw Exception(msg);
      }
      NetworkDebugLog.client(
        'Kitchen status updated: $orderId -> ${status.name}',
      );
    } on TimeoutException catch (e, st) {
      NetworkDebugLog.error(
        'updateKitchenStatus timeout',
        error: e,
        stackTrace: st,
      );
      rethrow;
    }
  }

  @override
  Future<void> markFoodDelivered(int tableNumber) async {
    final uri = _uri('/api/tables/$tableNumber/food-delivered');
    NetworkDebugLog.client('POST $uri');

    try {
      final response = await http
          .post(uri, headers: _headers())
          .timeout(_timeout);
      if (response.statusCode != 200) {
        final msg = 'markFoodDelivered failed: HTTP ${response.statusCode}';
        NetworkDebugLog.error(msg, error: response.body);
        throw Exception(msg);
      }
    } on TimeoutException catch (e, st) {
      NetworkDebugLog.error(
        'markFoodDelivered timeout',
        error: e,
        stackTrace: st,
      );
      rethrow;
    }
  }

  @override
  Future<void> markBillRequested(int tableNumber) async {
    final uri = _uri('/api/tables/$tableNumber/bill-requested');
    NetworkDebugLog.client('POST $uri');

    try {
      final response = await http
          .post(uri, headers: _headers())
          .timeout(_timeout);
      if (response.statusCode != 200) {
        final msg = 'markBillRequested failed: HTTP ${response.statusCode}';
        NetworkDebugLog.error(msg, error: response.body);
        throw Exception(msg);
      }
    } on TimeoutException catch (e, st) {
      NetworkDebugLog.error(
        'markBillRequested timeout',
        error: e,
        stackTrace: st,
      );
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
            headers: _headers(json: true),
            body: jsonEncode({'paymentMethod': paymentMethod}),
          )
          .timeout(_timeout);

      if (response.statusCode != 200) {
        final msg = 'completePayment failed: HTTP ${response.statusCode}';
        NetworkDebugLog.error(msg, error: response.body);
        throw Exception(msg);
      }
    } on TimeoutException catch (e, st) {
      NetworkDebugLog.error(
        'completePayment timeout',
        error: e,
        stackTrace: st,
      );
      rethrow;
    }
  }

  @override
  Future<void> cancelOrder(String orderId) async {
    final uri = _uri('/api/orders/$orderId/cancel');
    NetworkDebugLog.client('POST $uri');

    try {
      final response = await http
          .post(uri, headers: _headers(json: true), body: jsonEncode({}))
          .timeout(_timeout);
      if (response.statusCode != 200) {
        final msg = 'cancelOrder failed: HTTP ${response.statusCode}';
        NetworkDebugLog.error(msg, error: response.body);
        throw Exception(msg);
      }
    } on TimeoutException catch (e, st) {
      NetworkDebugLog.error('cancelOrder timeout', error: e, stackTrace: st);
      rethrow;
    }
  }

  @override
  Future<void> voidOrder({
    required String orderId,
    List<OrderItem>? items,
  }) async {
    final uri = _uri('/api/orders/$orderId/void');
    NetworkDebugLog.client('POST $uri');

    try {
      final body = <String, dynamic>{
        if (items != null)
          'items': items.map(StateJsonCodec.encodeOrderItem).toList(),
      };
      final response = await http
          .post(uri, headers: _headers(json: true), body: jsonEncode(body))
          .timeout(_timeout);
      if (response.statusCode != 200) {
        final msg = 'voidOrder failed: HTTP ${response.statusCode}';
        NetworkDebugLog.error(msg, error: response.body);
        throw Exception(msg);
      }
    } on TimeoutException catch (e, st) {
      NetworkDebugLog.error('voidOrder timeout', error: e, stackTrace: st);
      rethrow;
    }
  }

  @override
  Future<void> dispose() async {}
}
