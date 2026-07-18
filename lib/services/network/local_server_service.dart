import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../models/order_status.dart';
import '../order_service.dart';
import 'network_debug_log.dart';
import 'network_sync_status.dart';
import 'server_config.dart';
import 'state_json_codec.dart';
import 'websocket_service.dart';

/// HTTP + WebSocket LAN server on the billing master terminal.
class LocalServerService {
  LocalServerService._();
  static final LocalServerService instance = LocalServerService._();

  HttpServer? _server;
  OrderService? _orderService;

  bool get isRunning => _server != null;

  Future<void> start(OrderService orderService) async {
    if (_server != null) return;
    _orderService = orderService;

    NetworkDebugLog.server(
      'Starting LAN server on 0.0.0.0:${ServerConfig.port} '
      '(billing master)',
    );

    // Bind all IPv4 interfaces (0.0.0.0) — NOT loopback-only.
    _server = await HttpServer.bind(InternetAddress.anyIPv4, ServerConfig.port);
    final bound = _server!.address;
    NetworkDebugLog.server(
      'Bound to ${bound.address}:${ServerConfig.port} (0.0.0.0 / anyIPv4)',
    );
    await _logReachableAddresses();
    unawaited(_server!.listen(_handleRequest).asFuture());

    NetworkDebugLog.server(
      'Server listening — clients should use mode: '
      '${ServerConfig.deploymentDescription}',
    );
    NetworkSyncStatus.instance.setServerRunning(true);
    WebSocketService.instance.startKeepAlive();
  }

  Future<void> _logReachableAddresses() async {
    try {
      final interfaces = await NetworkInterface.list(
        includeLinkLocal: false,
        type: InternetAddressType.IPv4,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          NetworkDebugLog.server(
            'Reachable at http://${addr.address}:${ServerConfig.port}/api/state',
          );
        }
      }
      NetworkDebugLog.server(
        'Same-device clients: 127.0.0.1:${ServerConfig.port} | '
        'Emulator→host: 10.0.2.2:${ServerConfig.port}',
      );
    } catch (e) {
      NetworkDebugLog.error('Could not list network interfaces', error: e);
    }
  }

  Future<void> stop() async {
    NetworkDebugLog.server('Stopping LAN server');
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
      NetworkDebugLog.error('WebSocket upgrade failed — path ${request.uri.path}');
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }

    final path = request.uri.path;
    final method = request.method;
    NetworkDebugLog.server('HTTP $method $path');

    try {
      if (method == 'GET' && path == '/api/state') {
        final snapshot = service.currentSnapshot();
        NetworkDebugLog.server(
          'Serving state snapshot (${snapshot.orders.length} orders, '
          '${snapshot.tables.length} tables)',
        );
        await _respondJson(
          request,
          StateJsonCodec.encodeSnapshot(snapshot),
        );
        return;
      }

      if (method == 'POST' && path == '/api/orders') {
        final body = await _readJsonBody(request);
        final tableNumber = body['tableNumber'] as int;
        final items = (body['items'] as List<dynamic>)
            .map((e) => StateJsonCodec.decodeOrderItem(e as Map<String, dynamic>))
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

      final statusMatch = RegExp(r'^/api/orders/([^/]+)/status$').firstMatch(path);
      if (method == 'PATCH' && statusMatch != null) {
        final orderId = statusMatch.group(1)!;
        final body = await _readJsonBody(request);
        final status = OrderStatus.values.byName(body['status'] as String);
        NetworkDebugLog.server('Kitchen status update: $orderId -> ${status.name}');
        await service.updateKitchenStatus(orderId, status);
        await _respondOk(request);
        return;
      }

      final foodDeliveredMatch =
          RegExp(r'^/api/tables/(\d+)/food-delivered$').firstMatch(path);
      if (method == 'POST' && foodDeliveredMatch != null) {
        final tableNumber = int.parse(foodDeliveredMatch.group(1)!);
        NetworkDebugLog.server('Food delivered — table $tableNumber');
        await service.markFoodDelivered(tableNumber);
        await _respondOk(request);
        return;
      }

      final billMatch = RegExp(r'^/api/tables/(\d+)/bill-requested$').firstMatch(path);
      if (method == 'POST' && billMatch != null) {
        final tableNumber = int.parse(billMatch.group(1)!);
        NetworkDebugLog.server('Bill requested — table $tableNumber');
        await service.markBillRequested(tableNumber);
        await _respondOk(request);
        return;
      }

      final paymentMatch =
          RegExp(r'^/api/tables/(\d+)/complete-payment$').firstMatch(path);
      if (method == 'POST' && paymentMatch != null) {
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

      NetworkDebugLog.error('HTTP 404 — $method $path');
      request.response.statusCode = HttpStatus.notFound;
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

  Future<void> _respondJson(HttpRequest request, Map<String, dynamic> json) async {
    request.response.headers.contentType = ContentType.json;
    request.response.write(jsonEncode(json));
    await request.response.close();
  }

  Future<void> _respondOk(HttpRequest request) async {
    request.response.statusCode = HttpStatus.ok;
    await request.response.close();
  }
}
