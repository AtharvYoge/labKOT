import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../models/auth/staff_role.dart';
import '../../models/order_status.dart';
import '../auth/auth_guard.dart';
import '../auth/staff_auth_service.dart';
import '../configuration/configuration_service.dart';
import '../insights/ai_analytics_service.dart';
import '../logging/counter_file_log.dart';
import '../order_service.dart';
import '../owner/owner_analytics_service.dart';
import 'lan_beacon.dart';
import 'lan_ipv4.dart';
import 'network_debug_log.dart';
import 'network_sync_status.dart';
import 'port_bind_error.dart';
import 'server_config.dart';
import 'state_json_codec.dart';
import 'websocket_service.dart';

/// HTTP + WebSocket LAN server on the billing master terminal.
class LocalServerService {
  LocalServerService._();
  static final LocalServerService instance = LocalServerService._();

  HttpServer? _server;
  OrderService? _orderService;
  Timer? _lanRefreshTimer;

  bool get isRunning => _server != null;

  Future<void> start(OrderService orderService) async {
    if (_server != null) return;
    _orderService = orderService;

    NetworkDebugLog.server(
      'Starting LAN server on 0.0.0.0:${ServerConfig.port} '
      '(billing master)',
    );
    CounterFileLog.info('Starting LAN server on 0.0.0.0:${ServerConfig.port}');

    try {
      // Bind all IPv4 interfaces (0.0.0.0) — NOT loopback-only.
      _server = await HttpServer.bind(
        InternetAddress.anyIPv4,
        ServerConfig.port,
      );
    } catch (e) {
      final message = friendlyPortBindError(e, ServerConfig.port);
      NetworkDebugLog.error('HTTP bind failed', error: e);
      CounterFileLog.error(
        'HTTP bind failed on ${ServerConfig.port}',
        error: e,
      );
      NetworkSyncStatus.instance.markServerBindFailure(message);
      _orderService = null;
      return;
    }

    final bound = _server!.address;
    NetworkDebugLog.server(
      'Bound to ${bound.address}:${ServerConfig.port} (0.0.0.0 / anyIPv4)',
    );
    CounterFileLog.info(
      'HTTP/WebSocket listening on ${bound.address}:${ServerConfig.port}',
    );
    await refreshLanAddresses();
    unawaited(_server!.listen(_handleRequest).asFuture());

    NetworkDebugLog.server(
      'Server listening — clients should use mode: '
      '${ServerConfig.deploymentDescription}',
    );
    NetworkSyncStatus.instance.setServerRunning(true);
    WebSocketService.instance.startKeepAlive();
    unawaited(LanBeacon.instance.start());
    _startLanRefreshTimer();
  }

  /// Re-reads adapters and publishes the preferred restaurant LAN IPv4.
  Future<void> refreshLanAddresses() async {
    try {
      final hosts = <String>[];
      final interfaces = await NetworkInterface.list(
        includeLinkLocal: false,
        type: InternetAddressType.IPv4,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          hosts.add(addr.address);
        }
      }
      final selected = LanIpv4.select(hosts);
      NetworkSyncStatus.instance.setLanBindAddresses(selected.addresses);
      NetworkSyncStatus.instance.setPrimaryLanIp(selected.primary);
      if (selected.primary != null) {
        CounterFileLog.info(
          'LAN IPv4 ${selected.primary}:${ServerConfig.port} '
          '(${selected.addresses.join(', ')})',
        );
        NetworkDebugLog.server(
          'Reachable at http://${selected.primary}:${ServerConfig.port}/api/state',
        );
      } else {
        CounterFileLog.warn(
          'No restaurant LAN IPv4 detected — Counter is local-only until a network is available',
        );
        NetworkDebugLog.server('No non-loopback LAN IPv4 detected');
      }
    } catch (e) {
      NetworkDebugLog.error('Could not list network interfaces', error: e);
      CounterFileLog.error('Could not list network interfaces', error: e);
    }
  }

  void _startLanRefreshTimer() {
    _lanRefreshTimer?.cancel();
    if (!Platform.isWindows) return;
    _lanRefreshTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      unawaited(refreshLanAddresses());
    });
  }

  Future<void> stop() async {
    NetworkDebugLog.server('Stopping LAN server');
    CounterFileLog.info('Stopping LAN server');
    _lanRefreshTimer?.cancel();
    _lanRefreshTimer = null;
    await LanBeacon.instance.stop();
    await WebSocketService.instance.closeAll();
    await _server?.close(force: true);
    _server = null;
    _orderService = null;
    NetworkSyncStatus.instance.setServerRunning(false);
  }

  Future<void> _handleRequest(HttpRequest request) async {
    final service = _orderService;
    if (service == null) {
      NetworkDebugLog.error('Request rejected — server not initialized');
      request.response.statusCode = HttpStatus.serviceUnavailable;
      await request.response.close();
      return;
    }

    if (WebSocketTransformer.isUpgradeRequest(request)) {
      final wsPath = request.uri.path;
      if (wsPath == '/ws' || wsPath.startsWith('/ws')) {
        NetworkDebugLog.ws(
          'Upgrade from ${request.connectionInfo?.remoteAddress} path=$wsPath',
        );
        final socket = await WebSocketTransformer.upgrade(request);
        WebSocketService.instance.addClient(socket);
        return;
      }
      NetworkDebugLog.error(
        'WebSocket upgrade failed — path ${request.uri.path}',
      );
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }

    final path = request.uri.path;
    final method = request.method;
    NetworkDebugLog.server('HTTP $method $path');

    try {
      // Auth endpoints — always available (no-op useful when flag off).
      if (method == 'POST' && path == '/api/auth/login') {
        final body = await _readJsonBody(request);
        final pin = body['pin']?.toString() ?? '';
        try {
          // Ensure roster exists when staffAuth is first used.
          if (ConfigurationService.instance.features.isEnabled('staffAuth')) {
            await StaffAuthService.instance.ensureBootstrapOwner();
          }
          final session = await StaffAuthService.instance.loginWithPin(
            pin: pin,
            deviceLabel: body['deviceLabel']?.toString(),
            appFlavor: body['appFlavor']?.toString(),
          );
          await _respondJson(request, session.toPublicJson());
        } catch (e) {
          request.response.statusCode = HttpStatus.unauthorized;
          request.response.write(e.toString());
          await request.response.close();
        }
        return;
      }

      if (method == 'POST' && path == '/api/auth/logout') {
        final token = AuthGuard.extractToken(request);
        await StaffAuthService.instance.logout(token: token);
        await _respondOk(request);
        return;
      }

      if (method == 'GET' && path == '/api/auth/me') {
        if (!AuthGuard.enabled) {
          await _respondJson(request, {'staffAuth': false, 'anonymous': true});
          return;
        }
        final token = AuthGuard.extractToken(request);
        if (token == null) {
          request.response.statusCode = HttpStatus.unauthorized;
          await request.response.close();
          return;
        }
        final session = await StaffAuthService.instance.resolveToken(token);
        if (session == null) {
          request.response.statusCode = HttpStatus.unauthorized;
          await request.response.close();
          return;
        }
        await _respondJson(request, {
          'staffAuth': true,
          'user': {
            'userId': session.userId,
            'displayName': session.displayName,
            'role': session.role.storageValue,
          },
          'expiresAt': session.expiresAt.millisecondsSinceEpoch,
        });
        return;
      }

      if (method == 'GET' && path == '/api/state') {
        final snapshot = service.currentSnapshot();
        NetworkDebugLog.server(
          'Serving state snapshot (${snapshot.orders.length} orders, '
          '${snapshot.tables.length} tables)',
        );
        await _respondJson(request, StateJsonCodec.encodeSnapshot(snapshot));
        return;
      }

      if (method == 'GET' && path == '/api/configuration') {
        final config = ConfigurationService.instance.snapshot;
        NetworkDebugLog.server(
          'Serving configuration snapshot (v${config.configurationVersion})',
        );
        await _respondJson(request, config.toJson());
        return;
      }

      if (method == 'GET' && path == '/api/configuration/version') {
        final version = ConfigurationService.instance.configurationVersion;
        await _respondJson(request, {'configurationVersion': version});
        return;
      }

      // Read-only owner analytics — never mutates orders/tables/kitchen.
      if (method == 'GET' && path == '/api/owner/analytics') {
        await AuthGuard.require(request, StaffPermission.viewOwnerAnalytics);
        final analytics = await OwnerAnalyticsService().load();
        NetworkDebugLog.server(
          'Serving owner analytics '
          '(today=${analytics.today.orderCount} tickets)',
        );
        await _respondJson(request, analytics.toJson());
        return;
      }

      // Read-only AI insights — ledger heuristics only.
      if (method == 'GET' && path == '/api/owner/insights') {
        await AuthGuard.require(request, StaffPermission.viewOwnerAnalytics);
        if (!ConfigurationService.instance.features.isEnabled('aiInsights')) {
          request.response.statusCode = HttpStatus.notFound;
          await _respondJson(request, {
            'error': 'aiInsights_disabled',
            'message': 'Enable AI Insights in Studio features.',
          });
          return;
        }
        final insights = await AiAnalyticsService().load();
        NetworkDebugLog.server(
          'Serving AI insights (${insights.insights.length} items)',
        );
        await _respondJson(request, insights.toJson());
        return;
      }

      if (method == 'POST' && path == '/api/orders') {
        await AuthGuard.require(request, StaffPermission.createOrder);
        final body = await _readJsonBody(request);
        final tableNumber = body['tableNumber'] as int;
        final items = (body['items'] as List<dynamic>)
            .map(
              (e) => StateJsonCodec.decodeOrderItem(e as Map<String, dynamic>),
            )
            .toList();
        NetworkDebugLog.server(
          'Creating order — table $tableNumber, ${items.length} item(s)',
        );
        await service.addOrder(
          tableNumber: tableNumber,
          items: items,
          notes: body['notes'] as String?,
        );
        await _respondOk(request);
        return;
      }

      final statusMatch = RegExp(
        r'^/api/orders/([^/]+)/status$',
      ).firstMatch(path);
      if (method == 'PATCH' && statusMatch != null) {
        await AuthGuard.require(request, StaffPermission.kitchenStatus);
        final orderId = statusMatch.group(1)!;
        final body = await _readJsonBody(request);
        final status = OrderStatus.values.byName(body['status'] as String);
        NetworkDebugLog.server(
          'Kitchen status update: $orderId -> ${status.name}',
        );
        await service.updateKitchenStatus(orderId, status);
        await _respondOk(request);
        return;
      }

      final foodDeliveredMatch = RegExp(
        r'^/api/tables/(\d+)/food-delivered$',
      ).firstMatch(path);
      if (method == 'POST' && foodDeliveredMatch != null) {
        await AuthGuard.require(request, StaffPermission.deliverFood);
        final tableNumber = int.parse(foodDeliveredMatch.group(1)!);
        NetworkDebugLog.server('Food delivered — table $tableNumber');
        await service.markFoodDelivered(tableNumber);
        await _respondOk(request);
        return;
      }

      final billMatch = RegExp(
        r'^/api/tables/(\d+)/bill-requested$',
      ).firstMatch(path);
      if (method == 'POST' && billMatch != null) {
        await AuthGuard.require(request, StaffPermission.requestBill);
        final tableNumber = int.parse(billMatch.group(1)!);
        NetworkDebugLog.server('Bill requested — table $tableNumber');
        await service.markBillRequested(tableNumber);
        await _respondOk(request);
        return;
      }

      final paymentMatch = RegExp(
        r'^/api/tables/(\d+)/complete-payment$',
      ).firstMatch(path);
      if (method == 'POST' && paymentMatch != null) {
        await AuthGuard.require(request, StaffPermission.completePayment);
        final tableNumber = int.parse(paymentMatch.group(1)!);
        final body = await _readJsonBody(request);
        NetworkDebugLog.server('Payment complete — table $tableNumber');
        await service.completePayment(
          tableNumber,
          paymentMethod: body['paymentMethod'] as String? ?? 'cash',
        );
        await _respondOk(request);
        return;
      }

      final cancelMatch = RegExp(
        r'^/api/orders/([^/]+)/cancel$',
      ).firstMatch(path);
      if (method == 'POST' && cancelMatch != null) {
        await AuthGuard.require(request, StaffPermission.voidCancel);
        final orderId = cancelMatch.group(1)!;
        final body = await _readJsonBody(request);
        NetworkDebugLog.server('Cancel order $orderId');
        await service.cancelOrder(
          orderId: orderId,
          reason: body['reason'] as String?,
        );
        await _respondOk(request);
        return;
      }

      final voidMatch = RegExp(r'^/api/orders/([^/]+)/void$').firstMatch(path);
      if (method == 'POST' && voidMatch != null) {
        await AuthGuard.require(request, StaffPermission.voidCancel);
        final orderId = voidMatch.group(1)!;
        final body = await _readJsonBody(request);
        final rawItems = body['items'] as List<dynamic>?;
        final items = rawItems
            ?.map(
              (e) => StateJsonCodec.decodeOrderItem(e as Map<String, dynamic>),
            )
            .toList();
        NetworkDebugLog.server('Void order $orderId');
        await service.voidOrder(
          orderId: orderId,
          items: items,
          reason: body['reason'] as String?,
        );
        await _respondOk(request);
        return;
      }

      NetworkDebugLog.error('HTTP 404 — $method $path');
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
    } on AuthDenied catch (e) {
      NetworkDebugLog.server('HTTP 401/403 — $method $path (${e.message})');
      request.response.statusCode = HttpStatus.unauthorized;
      request.response.write(e.message);
      await request.response.close();
    } catch (e, st) {
      NetworkDebugLog.error(
        'HTTP handler error — $method $path',
        error: e,
        stackTrace: st,
      );
      request.response.statusCode = HttpStatus.internalServerError;
      request.response.write(e.toString());
      await request.response.close();
    }
  }

  Future<Map<String, dynamic>> _readJsonBody(HttpRequest request) async {
    final content = await utf8.decoder.bind(request).join();
    if (content.isEmpty) return {};
    return jsonDecode(content) as Map<String, dynamic>;
  }

  Future<void> _respondJson(
    HttpRequest request,
    Map<String, dynamic> json,
  ) async {
    request.response.headers.contentType = ContentType.json;
    request.response.write(jsonEncode(json));
    await request.response.close();
  }

  Future<void> _respondOk(HttpRequest request) async {
    request.response.statusCode = HttpStatus.ok;
    await request.response.close();
  }
}
