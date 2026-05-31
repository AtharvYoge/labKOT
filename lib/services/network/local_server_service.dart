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

    _server = await HttpServer.bind(InternetAddress.anyIPv4, ServerConfig.port);
    unawaited(_server!.listen(_handleRequest).asFuture());

    NetworkDebugLog.server(
      'Server listening — HTTP + WebSocket at '
      '${ServerConfig.host}:${ServerConfig.port}',
    );
    NetworkSyncStatus.instance.setServerRunning(true);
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
      if (request.uri.path == '/ws') {
        NetworkDebugLog.server('WebSocket upgrade from ${request.connectionInfo?.remoteAddress}');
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
        _broadcast();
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
        _broadcast();
        await _respondOk(request);
        return;
      }

      final foodDeliveredMatch =
          RegExp(r'^/api/tables/(\d+)/food-delivered$').firstMatch(path);
      if (method == 'POST' && foodDeliveredMatch != null) {
        final tableNumber = int.parse(foodDeliveredMatch.group(1)!);
        NetworkDebugLog.server('Food delivered — table $tableNumber');
        await service.markFoodDelivered(tableNumber);
        _broadcast();
        await _respondOk(request);
        return;
      }

      final billMatch = RegExp(r'^/api/tables/(\d+)/bill-requested$').firstMatch(path);
      if (method == 'POST' && billMatch != null) {
        final tableNumber = int.parse(billMatch.group(1)!);
        NetworkDebugLog.server('Bill requested — table $tableNumber');
        await service.markBillRequested(tableNumber);
        _broadcast();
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
        _broadcast();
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

  void _broadcast() {
    WebSocketService.instance.broadcastStateUpdated();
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
