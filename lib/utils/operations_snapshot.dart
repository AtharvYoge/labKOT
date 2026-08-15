import '../models/order_status.dart';
import '../models/restaurant_table.dart';
import '../models/table_status.dart';
import '../services/network/network_sync_status.dart';
import '../services/order_service.dart';

/// One derived attention line for the operations dashboard.
class AttentionItem {
  const AttentionItem({
    required this.message,
    required this.severity,
  });

  final String message;
  final AttentionSeverity severity;
}

enum AttentionSeverity { info, warning, urgent }

/// Immutable metrics snapshot computed once per OrderService notify.
///
/// Uses only live in-memory state. Historical sales live in the SQLite ledger
/// (`sales` / `sale_items`); the operations dashboard does not read them yet
/// (Step 3B).
class OperationsSnapshot {
  const OperationsSnapshot({
    required this.now,
    required this.totalTables,
    required this.activeTables,
    required this.statusCounts,
    required this.activeOrders,
    required this.kitchenNew,
    required this.kitchenPreparing,
    required this.kitchenReady,
    required this.pendingBills,
    required this.pendingAmount,
    required this.oldestBillingTable,
    required this.longestKitchenWait,
    required this.attentionItems,
    required this.systemOnline,
    required this.connectedDevices,
  });

  final DateTime now;
  final int totalTables;
  final int activeTables;
  final Map<TableStatus, int> statusCounts;
  final int activeOrders;
  final int kitchenNew;
  final int kitchenPreparing;
  final int kitchenReady;
  final int pendingBills;
  final double pendingAmount;
  final RestaurantTable? oldestBillingTable;
  final Duration? longestKitchenWait;
  final List<AttentionItem> attentionItems;
  final bool systemOnline;
  final int connectedDevices;

  int get kitchenActive => kitchenNew + kitchenPreparing + kitchenReady;

  factory OperationsSnapshot.from(
    OrderService service, {
    DateTime? now,
    Duration longWaitThreshold = const Duration(minutes: 15),
  }) {
    final clock = now ?? DateTime.now();
    final tables = service.tables;
    final orders = service.orders;
    final kitchenOrders = service.kitchenOrders;
    final billingTables = service.billingTables;

    final statusCounts = <TableStatus, int>{
      for (final status in TableStatus.values) status: 0,
    };
    for (final table in tables) {
      statusCounts[table.status] = (statusCounts[table.status] ?? 0) + 1;
    }

    final available = statusCounts[TableStatus.available] ?? 0;
    final activeTables = tables.length - available;

    var kitchenNew = 0;
    var kitchenPreparing = 0;
    var kitchenReady = 0;
    Duration? longestWait;
    for (final order in kitchenOrders) {
      switch (order.orderStatus) {
        case OrderStatus.newOrder:
          kitchenNew++;
        case OrderStatus.preparing:
          kitchenPreparing++;
        case OrderStatus.ready:
          kitchenReady++;
      }
      final wait = clock.difference(order.timestamp);
      if (longestWait == null || wait > longestWait) {
        longestWait = wait;
      }
    }

    var pendingAmount = 0.0;
    RestaurantTable? oldestBilling;
    DateTime? oldestRequest;
    for (final table in billingTables) {
      final check = service.tableCheckFor(table.number);
      if (check == null) continue;
      pendingAmount += check.finalTotal();
      final requested = check.billRequestedAt ?? check.openedAt;
      if (oldestRequest == null || requested.isBefore(oldestRequest)) {
        oldestRequest = requested;
        oldestBilling = table;
      }
    }

    final readyTables = statusCounts[TableStatus.ready] ?? 0;
    final attention = <AttentionItem>[];

    if (readyTables > 0) {
      attention.add(
        AttentionItem(
          message:
              '$readyTables order${readyTables == 1 ? '' : 's'} ready for pickup',
          severity: AttentionSeverity.urgent,
        ),
      );
    }
    if (billingTables.isNotEmpty) {
      attention.add(
        AttentionItem(
          message:
              '${billingTables.length} bill${billingTables.length == 1 ? '' : 's'} awaiting payment',
          severity: AttentionSeverity.warning,
        ),
      );
    }

    var longWaitCount = 0;
    for (final order in kitchenOrders) {
      if (clock.difference(order.timestamp) >= longWaitThreshold) {
        longWaitCount++;
      }
    }
    if (longWaitCount > 0) {
      attention.add(
        AttentionItem(
          message:
              '$longWaitCount kitchen order${longWaitCount == 1 ? '' : 's'} waiting over ${longWaitThreshold.inMinutes} min',
          severity: AttentionSeverity.warning,
        ),
      );
    }

    final network = NetworkSyncStatus.instance;
    final systemOnline = network.role == NetworkRole.master
        ? network.serverRunning
        : network.isOperational;

    if (!systemOnline) {
      attention.add(
        const AttentionItem(
          message: 'System needs attention — check Counter connection',
          severity: AttentionSeverity.urgent,
        ),
      );
    }

    return OperationsSnapshot(
      now: clock,
      totalTables: tables.length,
      activeTables: activeTables,
      statusCounts: statusCounts,
      activeOrders: orders.length,
      kitchenNew: kitchenNew,
      kitchenPreparing: kitchenPreparing,
      kitchenReady: kitchenReady,
      pendingBills: billingTables.length,
      pendingAmount: pendingAmount,
      oldestBillingTable: oldestBilling,
      longestKitchenWait: kitchenOrders.isEmpty ? null : longestWait,
      attentionItems: attention,
      systemOnline: systemOnline,
      connectedDevices: network.websocketClientCount,
    );
  }
}
