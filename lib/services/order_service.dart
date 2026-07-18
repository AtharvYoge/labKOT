import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/order_item.dart';
import '../models/order_model.dart';
import '../models/order_status.dart';
import '../models/restaurant_table.dart';
import '../models/table_status.dart';
import '../models/waiter_notification.dart';
import 'network/local_database_backend.dart';
import 'network/local_server_service.dart';
import 'network/network_debug_log.dart';
import 'network/network_sync_status.dart';
import 'network/order_backend.dart';
import 'network/remote_network_backend.dart';
import 'network/restaurant_state_snapshot.dart';
import 'network/server_config.dart';
import 'network/sync_client_service.dart';
import 'network/websocket_service.dart';

/// Central operational store for waiter, kitchen, and billing UIs.
///
/// - **Master** (billing): owns SQLite via [LocalDatabaseBackend] + LAN server.
/// - **Client** (waiter/kitchen): syncs via HTTP/WebSocket to master.
/// - **Local** (tests): in-process SQLite only, no network.
class OrderService extends ChangeNotifier {
  final OrderBackend _backend;
  final bool _enablePolling;
  final bool _isMaster;
  final bool _isClient;

  final List<OrderModel> _orders = [];
  final List<RestaurantTable> _tables = [];
  final List<WaiterNotification> _pendingWaiterNotifications = [];
  final Set<String> _announcedReadyOrderIds = {};
  final Set<String> _receivedNotificationIds = {};

  Timer? _pollTimer;
  bool _isReloading = false;
  bool _reloadQueued = false;
  SyncClientService? _syncClient;
  late final Future<void> _initialized;

  static const Duration refreshInterval = Duration(seconds: 2);

  /// Billing master terminal — SQLite + local LAN server.
  factory OrderService.master({bool resetOnStart = false}) {
    return OrderService._(
      backend: LocalDatabaseBackend(),
      enablePolling: false,
      resetOnStart: resetOnStart,
      isMaster: true,
      isClient: false,
    );
  }

  /// Waiter or kitchen client — no local operational database.
  factory OrderService.client({String? host, int? port}) {
    return OrderService._(
      backend: RemoteNetworkBackend(host: host, port: port),
      enablePolling: false,
      resetOnStart: false,
      isMaster: false,
      isClient: true,
    );
  }

  /// Unit/widget tests — local SQLite only.
  factory OrderService.local({
    bool enablePolling = false,
    bool resetOnStart = false,
  }) {
    return OrderService._(
      backend: LocalDatabaseBackend(),
      enablePolling: enablePolling,
      resetOnStart: resetOnStart,
      isMaster: false,
      isClient: false,
    );
  }

  /// Backward-compatible default for existing tests.
  factory OrderService({bool enablePolling = true, bool resetOnStart = false}) {
    return OrderService.local(
      enablePolling: enablePolling,
      resetOnStart: resetOnStart,
    );
  }

  OrderService._({
    required OrderBackend backend,
    required bool enablePolling,
    required bool resetOnStart,
    required bool isMaster,
    required bool isClient,
  })  : _backend = backend,
        _enablePolling = enablePolling,
        _isMaster = isMaster,
        _isClient = isClient {
    _initialized = _initialize(resetOnStart: resetOnStart);
  }

  Future<void> get initialized => _initialized;

  List<OrderModel> get orders => List.unmodifiable(_orders);
  List<RestaurantTable> get tables => List.unmodifiable(_tables);

  List<OrderModel> get sortedOrders {
    final sorted = List<OrderModel>.from(_orders);
    sorted.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return sorted;
  }

  List<OrderModel> get kitchenOrders {
    return sortedOrders.where((order) {
      final status = statusForTable(order.tableNumber);
      return status == TableStatus.occupied ||
          status == TableStatus.preparing ||
          status == TableStatus.ready;
    }).toList();
  }

  List<RestaurantTable> get billingTables {
    return _tables.where((t) => t.status == TableStatus.billing).toList();
  }

  List<RestaurantTable> tablesAssignedToWaiter(String waiterId) {
    if (waiterId != 'waiter-1') return const [];
    return List<RestaurantTable>.from(_tables);
  }

  List<RestaurantTable> readyQueueForWaiter(String waiterId) {
    return tablesAssignedToWaiter(waiterId)
        .where((table) => table.status == TableStatus.ready)
        .toList();
  }

  List<RestaurantTable> billRequestQueueForWaiter(String waiterId) {
    return tablesAssignedToWaiter(waiterId)
        .where((table) => table.status == TableStatus.dining)
        .toList();
  }

  int get orderCount => _orders.length;

  List<WaiterNotification> consumeWaiterNotifications() {
    final notifications =
        List<WaiterNotification>.from(_pendingWaiterNotifications);
    _pendingWaiterNotifications.clear();
    return notifications;
  }

  TableStatus statusForTable(int tableNumber) {
    return _findTable(tableNumber)?.status ?? TableStatus.available;
  }

  RestaurantStateSnapshot currentSnapshot() {
    return RestaurantStateSnapshot(
      orders: List<OrderModel>.from(_orders),
      tables: List<RestaurantTable>.from(_tables),
      pendingNotifications:
          List<WaiterNotification>.from(_pendingWaiterNotifications),
    );
  }

  Future<void> addOrder({
    required int tableNumber,
    required List<OrderItem> items,
    String? notes,
  }) async {
    if (items.isEmpty) return;
    await _backend.addOrder(
      tableNumber: tableNumber,
      items: items,
      notes: notes,
    );
    await reloadFromBackend();
    _broadcastIfMaster('OrderPlaced');
  }

  Future<void> updateKitchenStatus(String orderId, OrderStatus status) async {
    if (!OrderStatusX.kitchenStatuses.contains(status)) return;
    await _backend.updateKitchenStatus(orderId, status);
    await reloadFromBackend();
    _broadcastIfMaster('KitchenStatusUpdated');
  }

  Future<void> markFoodDelivered(int tableNumber) async {
    if (statusForTable(tableNumber) != TableStatus.ready) return;
    await _backend.markFoodDelivered(tableNumber);
    await reloadFromBackend();
    _broadcastIfMaster('FoodDelivered');
  }

  Future<void> markBillRequested(int tableNumber) async {
    if (statusForTable(tableNumber) != TableStatus.dining) return;
    await _backend.markBillRequested(tableNumber);
    await reloadFromBackend();
    _broadcastIfMaster('BillRequested');
  }

  Future<void> completePayment(
    int tableNumber, {
    String paymentMethod = 'cash',
  }) async {
    if (statusForTable(tableNumber) != TableStatus.billing) return;
    await _backend.completePayment(
      tableNumber,
      paymentMethod: paymentMethod,
    );
    await reloadFromBackend();
    _broadcastIfMaster('PaymentCompleted');
  }

  /// Called when WebSocket pushes [state_updated] from billing master.
  Future<void> syncFromServerPush({String reason = 'state_updated'}) async {
    NetworkDebugLog.sync('Reloading restaurant state (push: $reason)');
    final ok = await reloadFromBackend(throwOnError: false);
    if (ok) {
      NetworkDebugLog.ui(
        'Kitchen/waiter state applied — ${_orders.length} orders, '
        '${_tables.length} tables, listeners notified',
      );
    }
  }

  OrderModel? findOrderById(String orderId) {
    for (final order in _orders) {
      if (order.orderId == orderId) return order;
    }
    return null;
  }

  OrderModel? activeOrderForTable(int tableNumber) {
    for (final order in _orders) {
      if (order.tableNumber == tableNumber) return order;
    }
    return null;
  }

  /// Returns true if state was loaded successfully.
  Future<bool> reloadFromBackend({bool throwOnError = true}) async {
    if (_isReloading) {
      _reloadQueued = true;
      NetworkDebugLog.sync('Reload in progress — queuing follow-up refresh');
      return false;
    }
    _isReloading = true;
    var success = false;
    try {
      NetworkDebugLog.sync(
        'Reloading operational state from backend '
        '(${ServerConfig.host}:${ServerConfig.port})',
      );
      final snapshot = await _backend.fetchState();
      _applySnapshot(snapshot);
      NetworkSyncStatus.instance.recordSyncSuccess(
        orderCount: snapshot.orders.length,
        tableCount: snapshot.tables.length,
      );
      NetworkDebugLog.sync(
        'Sync complete — ${snapshot.orders.length} orders, '
        '${snapshot.tables.length} tables',
      );
      success = true;
    } catch (e, st) {
      NetworkDebugLog.error('State sync failed', error: e, stackTrace: st);
      if (_isClient) {
        NetworkSyncStatus.instance.markHttpFailure(e.toString());
      }
      if (throwOnError) rethrow;
    } finally {
      _isReloading = false;
      if (_reloadQueued) {
        _reloadQueued = false;
        NetworkDebugLog.sync('Running queued reload');
        unawaited(reloadFromBackend(throwOnError: throwOnError));
      }
    }
    return success;
  }

  void _broadcastIfMaster(String reason) {
    if (!_isMaster) return;
    WebSocketService.instance.broadcastStateUpdated(reason: reason);
  }

  void _applySnapshot(RestaurantStateSnapshot snapshot) {
    _orders
      ..clear()
      ..addAll(snapshot.orders);
    _tables
      ..clear()
      ..addAll(snapshot.tables);

    if (snapshot.pendingNotifications.isNotEmpty) {
      for (final notification in snapshot.pendingNotifications) {
        if (_receivedNotificationIds.add(notification.id)) {
          _pendingWaiterNotifications.add(notification);
        }
      }
    } else if (!_isClient) {
      _queueReadyNotifications();
    }

    notifyListeners();
    NetworkDebugLog.ui(
      'OrderService notifyListeners — ${_orders.length} orders, '
      '${_tables.length} tables',
    );
  }

  void _queueReadyNotifications() {
    for (final order in _orders) {
      if (order.orderStatus == OrderStatus.ready &&
          !_announcedReadyOrderIds.contains(order.orderId)) {
        _announcedReadyOrderIds.add(order.orderId);
        _pendingWaiterNotifications.add(
          WaiterNotification(
            id: '${order.orderId}_ready',
            message: 'Table ${order.tableNumber} is ready for pickup.',
            createdAt: DateTime.now(),
            orderId: order.orderId,
            tableNumber: order.tableNumber,
          ),
        );
      }
      if (order.orderStatus != OrderStatus.ready) {
        _announcedReadyOrderIds.remove(order.orderId);
      }
    }
  }

  Future<void> _initialize({required bool resetOnStart}) async {
    if (_isMaster) {
      NetworkSyncStatus.instance.configure(
        role: NetworkRole.master,
        host: ServerConfig.host,
        port: ServerConfig.port,
      );
      NetworkDebugLog.server('OrderService initialized as MASTER');
    } else if (_isClient) {
      NetworkSyncStatus.instance.configure(
        role: NetworkRole.client,
        host: ServerConfig.host,
        port: ServerConfig.port,
      );
      NetworkDebugLog.client(
        'OrderService initialized as CLIENT → '
        '${ServerConfig.host}:${ServerConfig.port}',
      );
    } else {
      NetworkSyncStatus.instance.configure(role: NetworkRole.local);
      NetworkDebugLog.sync('OrderService initialized as LOCAL (tests/offline)');
    }

    await _backend.initialize(resetOnStart: resetOnStart);

    if (_isMaster) {
      await reloadFromBackend();
      await LocalServerService.instance.start(this);
    } else if (_isClient) {
      await _connectClientWithRetry();
      _syncClient = SyncClientService(this);
      await _syncClient!.connect();
      NetworkDebugLog.client('Client sync pipeline ready (WebSocket + HTTP backup)');
      _startClientLiveSync();
    } else {
      await reloadFromBackend();
    }

    if (_enablePolling) {
      _pollTimer = Timer.periodic(refreshInterval, (_) {
        unawaited(reloadFromBackend(throwOnError: false));
      });
    }
  }

  /// Retries until billing master responds with table layout.
  Future<void> _connectClientWithRetry() async {
    NetworkSyncStatus.instance.setWaitingForServer(true);
    var attempt = 0;

    while (true) {
      attempt++;
      NetworkSyncStatus.instance.recordConnectionAttempt(attempt);
      NetworkDebugLog.client(
        'Connection attempt #$attempt → '
        '${ServerConfig.host}:${ServerConfig.port} '
        '(${ServerConfig.deploymentDescription})',
      );
      NetworkSyncStatus.instance.setHttpConnecting();

      final ok = await reloadFromBackend(throwOnError: false);
      if (ok && _tables.isNotEmpty) {
        NetworkDebugLog.client(
          'Billing server connected — loaded ${_tables.length} tables',
        );
        NetworkSyncStatus.instance.setWaitingForServer(false);
        return;
      }

      NetworkDebugLog.client(
        'Billing server not ready (attempt #$attempt) — retry in 2s',
      );
      NetworkSyncStatus.instance.markHttpWaiting(
        'Waiting for billing server at ${ServerConfig.host}:${ServerConfig.port}',
      );
      await Future<void>.delayed(const Duration(seconds: 2));
    }
  }

  /// WebSocket for instant updates + periodic HTTP backup if an event is missed.
  void _startClientLiveSync() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 4), (_) async {
      if (!_isClient) return;
      final wsConnected =
          NetworkSyncStatus.instance.websocketStatus ==
              WebSocketConnectionStatus.connected;
      if (!wsConnected) {
        NetworkDebugLog.sync('Backup HTTP sync (WebSocket offline)');
      }
      await reloadFromBackend(throwOnError: false);
    });
  }

  RestaurantTable? _findTable(int tableNumber) {
    for (final table in _tables) {
      if (table.number == tableNumber) return table;
    }
    return null;
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    unawaited(_syncClient?.dispose());
    if (_isMaster) {
      unawaited(LocalServerService.instance.stop());
    }
    unawaited(_backend.dispose());
    super.dispose();
  }
}
