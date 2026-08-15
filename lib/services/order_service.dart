import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/billing/payment_method.dart';
import '../models/billing/table_check.dart';
import '../models/order_item.dart';
import '../models/order_model.dart';
import '../models/order_status.dart';
import '../models/restaurant_table.dart';
import '../models/table_status.dart';
import '../models/waiter_notification.dart';
import 'configuration/configuration_service.dart';
import '../runtime/runtime_bootstrap.dart';
import 'cloud/cloud_backup_service.dart';
import 'network/lan_endpoint_store.dart';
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
import 'printing/kitchen_print_service.dart';
import 'printing/print_history_service.dart';
import 'hardware/quikot_event_sync_service.dart';
import '../models/printing/kitchen_print_job.dart';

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
  final bool _syncConfiguration;

  final List<OrderModel> _orders = [];
  final List<RestaurantTable> _tables = [];
  final List<WaiterNotification> _pendingWaiterNotifications = [];
  final Set<String> _announcedReadyOrderIds = {};
  final Set<String> _receivedNotificationIds = {};

  Timer? _pollTimer;
  bool _isReloading = false;
  bool _reloadQueued = false;
  bool _disposed = false;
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
      syncConfiguration: true,
    );
  }

  /// Waiter or kitchen client — no local operational database.
  ///
  /// Set [syncConfiguration] false for Kitchen (config engine out of scope).
  factory OrderService.client({
    String? host,
    int? port,
    bool syncConfiguration = true,
  }) {
    return OrderService._(
      backend: RemoteNetworkBackend(host: host, port: port),
      enablePolling: false,
      resetOnStart: false,
      isMaster: false,
      isClient: true,
      syncConfiguration: syncConfiguration,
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
      syncConfiguration: true,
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
    required this._backend,
    required this._enablePolling,
    required bool resetOnStart,
    required this._isMaster,
    required this._isClient,
    required this._syncConfiguration,
  }) {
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
    if (!_isClient) {
      await _enqueueKitchenPrintForLatestOrder(tableNumber);
    }
  }

  /// Step 7.5 — KOT print on billing authority (master / local) when enabled.
  Future<void> _enqueueKitchenPrintForLatestOrder(int tableNumber) async {
    OrderModel? latest;
    for (final order in _orders) {
      if (order.tableNumber != tableNumber) continue;
      if (latest == null || order.timestamp.isAfter(latest.timestamp)) {
        latest = order;
      }
    }
    if (latest == null) return;
    try {
      final jobs = await KitchenPrintService.instance
          .enqueueRoutedJobsForOrder(latest);
      // Step 7.6 — alert paired QuiKOT kitchen devices after successful KOT.
      final printed = [
        for (final job in jobs)
          if (job.status == KitchenPrintJobStatus.printed) job,
      ];
      if (printed.isNotEmpty) {
        await QuikotEventSyncService.instance.onKitchenTicketPrinted(
          orderId: latest.orderId,
          tableNumber: latest.tableNumber,
          textPreview: printed.first.textPreview,
        );
      }
    } catch (e, st) {
      NetworkDebugLog.error(
        'Kitchen print enqueue failed',
        error: e,
        stackTrace: st,
      );
    }
  }

  /// Persist the void first, then print VOID tickets from the pre-mutation snapshot.
  Future<void> voidOrder({
    required String orderId,
    List<OrderItem>? items,
    String? reason,
  }) async {
    final order = findOrderById(orderId);
    if (order == null) return;

    await _backend.voidOrder(orderId: orderId, items: items);
    await reloadFromBackend();
    _broadcastIfMaster('OrderVoided');
    if (!_isClient) {
      await _enqueueVoidOrCancelKitchenPrint(
        order,
        ticketKind: KitchenTicketKind.voidTicket,
        items: items,
        reason: reason,
      );
      await _syncQuikotKitchenState('OrderVoided');
    }
  }

  /// Persist the cancel first, then print CANCEL tickets from the snapshot.
  Future<void> cancelOrder({
    required String orderId,
    String? reason,
  }) async {
    final order = findOrderById(orderId);
    if (order == null) return;

    await _backend.cancelOrder(orderId);
    await reloadFromBackend();
    _broadcastIfMaster('OrderCancelled');
    if (!_isClient) {
      await _enqueueVoidOrCancelKitchenPrint(
        order,
        ticketKind: KitchenTicketKind.cancelTicket,
        reason: reason,
      );
      await _syncQuikotKitchenState('OrderCancelled');
    }
  }

  Future<void> _enqueueVoidOrCancelKitchenPrint(
    OrderModel order, {
    required KitchenTicketKind ticketKind,
    List<OrderItem>? items,
    String? reason,
  }) async {
    try {
      final List<KitchenPrintJob> jobs;
      if (ticketKind == KitchenTicketKind.cancelTicket) {
        jobs = await KitchenPrintService.instance.enqueueCancelJobsForOrder(
          order,
          reason: reason,
        );
      } else {
        jobs = await KitchenPrintService.instance.enqueueVoidJobsForOrder(
          order,
          items: items,
          reason: reason,
        );
      }
      final printed = [
        for (final job in jobs)
          if (job.status == KitchenPrintJobStatus.printed) job,
      ];
      if (printed.isNotEmpty) {
        await QuikotEventSyncService.instance.onKitchenTicketVoided(
          orderId: order.orderId,
          tableNumber: order.tableNumber,
          ticketKind: ticketKind,
          textPreview: printed.first.textPreview,
          reason: reason,
        );
      }
    } catch (e, st) {
      NetworkDebugLog.error(
        'Kitchen ${ticketKind.headerLabel} print enqueue failed',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<void> updateKitchenStatus(String orderId, OrderStatus status) async {
    if (!OrderStatusX.kitchenStatuses.contains(status)) return;
    await _backend.updateKitchenStatus(orderId, status);
    await reloadFromBackend();
    _broadcastIfMaster('KitchenStatusUpdated');
    if (!_isClient) {
      await _syncQuikotKitchenState('KitchenStatusUpdated');
    }
  }

  Future<void> markFoodDelivered(int tableNumber) async {
    if (statusForTable(tableNumber) != TableStatus.ready) return;
    await _backend.markFoodDelivered(tableNumber);
    await reloadFromBackend();
    _broadcastIfMaster('FoodDelivered');
    if (!_isClient) {
      await _syncQuikotKitchenState('FoodDelivered');
    }
  }

  Future<void> markBillRequested(int tableNumber) async {
    if (statusForTable(tableNumber) != TableStatus.dining) return;
    await _backend.markBillRequested(tableNumber);
    await reloadFromBackend();
    _broadcastIfMaster('BillRequested');
    if (!_isClient) {
      try {
        await QuikotEventSyncService.instance.notifyWaiterCallDevices(
          tableNumber: tableNumber,
          reason: 'bill_requested',
        );
      } catch (e, st) {
        NetworkDebugLog.error(
          'QuiKOT waiter-call notify failed',
          error: e,
          stackTrace: st,
        );
      }
    }
  }

  /// Step 7.6 — push coarse kitchen state to paired QuiKOT devices.
  Future<void> _syncQuikotKitchenState(String reason) async {
    try {
      final active = _orders
          .where(
            (o) =>
                o.orderStatus == OrderStatus.newOrder ||
                o.orderStatus == OrderStatus.preparing ||
                o.orderStatus == OrderStatus.ready,
          )
          .length;
      await QuikotEventSyncService.instance.syncKitchenState(
        activeTicketCount: active,
        reason: reason,
      );
    } catch (e, st) {
      NetworkDebugLog.error(
        'QuiKOT kitchen state sync failed',
        error: e,
        stackTrace: st,
      );
    }
  }

  /// In-flight payment gates per table (coalesce UI double-taps).
  final Map<int, Future<void>> _paymentGates = {};

  Future<void> completePayment(
    int tableNumber, {
    String paymentMethod = 'cash',
  }) async {
    if (statusForTable(tableNumber) != TableStatus.billing) return;

    final prior = _paymentGates[tableNumber];
    final gate = Completer<void>();
    _paymentGates[tableNumber] = gate.future;
    try {
      if (prior != null) await prior;
      // Re-check after waiting — prior call may have finished payment.
      if (statusForTable(tableNumber) != TableStatus.billing) return;
      final table = _findTable(tableNumber);
      final check = tableCheckFor(tableNumber);
      await _backend.completePayment(
        tableNumber,
        paymentMethod: paymentMethod,
      );
      await reloadFromBackend();
      _broadcastIfMaster('PaymentCompleted');
      if (!_isClient && table != null && check != null && check.isNotEmpty) {
        await _deliverPaidReceipt(
          table: table,
          order: check.billingView,
          paymentMethod: PaymentMethodX.parse(paymentMethod),
        );
      }
    } finally {
      gate.complete();
      if (identical(_paymentGates[tableNumber], gate.future)) {
        _paymentGates.remove(tableNumber);
      }
    }
  }

  /// Paid receipt via existing [PrintHistoryService] pipeline — never blocks
  /// the ledger write. Optional cash-drawer pulse when tender is cash.
  Future<void> _deliverPaidReceipt({
    required RestaurantTable table,
    required OrderModel order,
    required PaymentMethod paymentMethod,
  }) async {
    if (ConfigurationService.instance.printers.printers.isEmpty) return;
    try {
      await PrintHistoryService.instance.deliverReceiptCopies(
        table: table,
        order: order,
        paymentMethod: paymentMethod,
        gstRate: ConfigurationService.instance.taxRate,
        openCashDrawer: paymentMethod == PaymentMethod.cash,
      );
    } catch (e, st) {
      NetworkDebugLog.error(
        'Receipt print delivery failed',
        error: e,
        stackTrace: st,
      );
    }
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

  /// First open order for a table (kitchen/waiter round helpers).
  ///
  /// Billing totals must use [tableCheckFor] / [unpaidOrdersForTable] instead —
  /// multi-round tables have multiple orders.
  OrderModel? activeOrderForTable(int tableNumber) {
    for (final order in _orders) {
      if (order.tableNumber == tableNumber) return order;
    }
    return null;
  }

  /// Every unpaid operational order for [tableNumber] (canonical billing set).
  List<OrderModel> unpaidOrdersForTable(int tableNumber) {
    return TableCheck.unpaidOrdersForTable(_orders, tableNumber);
  }

  /// Aggregated unpaid check for Counter / dashboard — same set payment writes.
  TableCheck? tableCheckFor(int tableNumber) {
    final check = TableCheck.forTable(_orders, tableNumber);
    return check.isEmpty ? null : check;
  }

  /// Returns true if state was loaded successfully.
  Future<bool> reloadFromBackend({bool throwOnError = true}) async {
    if (_disposed) return false;
    if (_isClient && !_clientCanDial()) {
      return false;
    }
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
      if (_reloadQueued && !_disposed) {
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

    if (_disposed) return;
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
      await ConfigurationService.instance.initialize(isOwner: true);
      RuntimeBootstrap.ensureInitialized();
      await reloadFromBackend();
      if (_disposed) return;
      await _restorePrintState();
      try {
        await LocalServerService.instance.start(this);
      } catch (e, st) {
        NetworkDebugLog.error(
          'LAN server failed to start',
          error: e,
          stackTrace: st,
        );
      }
      await CloudBackupService.instance.start(isMaster: true);
    } else if (_isClient) {
      await ConfigurationService.instance.initialize(isOwner: false);
      RuntimeBootstrap.ensureInitialized();
      await _connectClientWithRetry();
      if (_disposed) return;
      if (_syncConfiguration) {
        await ConfigurationService.instance.syncFromServer();
      }
      if (_disposed) return;
      _syncClient = SyncClientService(
        this,
        syncConfiguration: _syncConfiguration,
      );
      await _syncClient!.connect();
      if (_disposed) return;
      NetworkDebugLog.client('Client sync pipeline ready (WebSocket + HTTP backup)');
      _startClientLiveSync();
      await CloudBackupService.instance.start(isMaster: false);
    } else {
      await ConfigurationService.instance.initialize(isOwner: true);
      RuntimeBootstrap.ensureInitialized();
      await reloadFromBackend();
      if (_disposed) return;
      await _restorePrintState();
      await CloudBackupService.instance.start(isMaster: true);
    }

    if (_enablePolling && !_disposed) {
      _pollTimer = Timer.periodic(refreshInterval, (_) {
        if (_disposed) return;
        unawaited(reloadFromBackend(throwOnError: false));
      });
    }
  }

  /// Retries until billing master responds with table layout.
  Future<void> _connectClientWithRetry() async {
    NetworkSyncStatus.instance.setWaitingForServer(true);
    var attempt = 0;

    while (!_disposed) {
      if (!_clientCanDial()) {
        NetworkSyncStatus.instance.configure(
          role: NetworkRole.client,
          host: ServerConfig.host,
          port: ServerConfig.port,
        );
        NetworkSyncStatus.instance.markHttpWaiting(
          'Enter the Counter IP from LabKOT Counter → Settings, or tap Find Counter.',
        );
        await Future<void>.delayed(const Duration(milliseconds: 400));
        continue;
      }

      attempt++;
      NetworkSyncStatus.instance.configure(
        role: NetworkRole.client,
        host: ServerConfig.host,
        port: ServerConfig.port,
      );
      NetworkSyncStatus.instance.recordConnectionAttempt(attempt);
      NetworkDebugLog.client(
        'Connection attempt #$attempt → '
        '${ServerConfig.host}:${ServerConfig.port} '
        '(${ServerConfig.deploymentDescription})',
      );
      NetworkSyncStatus.instance.setHttpConnecting();

      final ok = await reloadFromBackend(throwOnError: false);
      if (_disposed) return;
      if (ok && _tables.isNotEmpty) {
        NetworkDebugLog.client(
          'Billing server connected — loaded ${_tables.length} tables',
        );
        NetworkSyncStatus.instance.setWaitingForServer(false);
        unawaited(LanEndpointStore.instance.save());
        return;
      }

      NetworkDebugLog.client(
        'Billing server not ready (attempt #$attempt) — retry in 2s',
      );
      NetworkSyncStatus.instance.markHttpWaiting(
        'Waiting for Counter at ${ServerConfig.host}:${ServerConfig.port}',
      );
      await Future<void>.delayed(const Duration(seconds: 2));
    }
  }

  Future<void> _restorePrintState() async {
    try {
      await PrintHistoryService.instance.restoreFromStore();
      await KitchenPrintService.instance.restoreFromStore();
    } catch (e, st) {
      NetworkDebugLog.error(
        'Print job/history restore failed',
        error: e,
        stackTrace: st,
      );
    }
  }

  /// WebSocket for instant updates + periodic HTTP backup if an event is missed.
  void _startClientLiveSync() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 4), (_) async {
      if (!_isClient) return;
      if (!_clientCanDial()) return;
      final wsConnected =
          NetworkSyncStatus.instance.websocketStatus ==
              WebSocketConnectionStatus.connected;
      if (!wsConnected) {
        NetworkDebugLog.sync('Backup HTTP sync (WebSocket offline)');
      }
      await reloadFromBackend(throwOnError: false);
    });
  }

  bool _clientCanDial() {
    final backend = _backend;
    if (backend is RemoteNetworkBackend && backend.hasPinnedHost) {
      return backend.resolvedHost.trim().isNotEmpty;
    }
    return ServerConfig.isClientEndpointReady;
  }

  /// Drop stale floor data and retry HTTP/WebSocket after a Counter IP change.
  Future<void> retargetClientEndpoint() async {
    if (!_isClient || _disposed) return;
    _orders.clear();
    _tables.clear();
    _pendingWaiterNotifications.clear();
    notifyListeners();
    NetworkSyncStatus.instance.setWaitingForServer(true);
    NetworkSyncStatus.instance.configure(
      role: NetworkRole.client,
      host: ServerConfig.host,
      port: ServerConfig.port,
    );
    if (!_clientCanDial()) return;
    final ok = await reloadFromBackend(throwOnError: false);
    if (_disposed) return;
    if (ok && _tables.isNotEmpty) {
      NetworkSyncStatus.instance.setWaitingForServer(false);
      unawaited(LanEndpointStore.instance.save());
    }
    unawaited(_syncClient?.connect());
  }

  RestaurantTable? _findTable(int tableNumber) {
    for (final table in _tables) {
      if (table.number == tableNumber) return table;
    }
    return null;
  }

  @override
  void dispose() {
    _disposed = true;
    _pollTimer?.cancel();
    unawaited(_syncClient?.dispose());
    if (_isMaster) {
      unawaited(LocalServerService.instance.stop());
    }
    unawaited(CloudBackupService.instance.stop());
    unawaited(_backend.dispose());
    super.dispose();
  }
}
