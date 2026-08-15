import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../order_item.dart';
import '../order_model.dart';
import '../order_status.dart';
import '../sale.dart';
import '../sale_item.dart';
import '../../utils/currency_formatter.dart';

/// Canonical unpaid check for one table.
///
/// Counter UI, [completePayment], and the sales ledger must all use
/// [unpaidOrdersForTable] — every open operational order for the table —
/// so multi-round sends cannot diverge between display and payment.
class TableCheck {
  const TableCheck({
    required this.tableNumber,
    required this.orders,
  });

  final int tableNumber;

  /// Open orders for this table, oldest first (kitchen send order).
  final List<OrderModel> orders;

  /// Same selection rule used by payment / ledger.
  static List<OrderModel> unpaidOrdersForTable(
    Iterable<OrderModel> allOrders,
    int tableNumber,
  ) {
    final list =
        allOrders.where((o) => o.tableNumber == tableNumber).toList()
          ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return list;
  }

  factory TableCheck.forTable(
    Iterable<OrderModel> allOrders,
    int tableNumber,
  ) {
    return TableCheck(
      tableNumber: tableNumber,
      orders: unpaidOrdersForTable(allOrders, tableNumber),
    );
  }

  bool get isEmpty => orders.isEmpty;
  bool get isNotEmpty => orders.isNotEmpty;

  /// Number of kitchen sends / rounds on this check.
  int get roundCount => orders.length;

  /// Stable ledger id for this unpaid set — retries / races reuse the same PK.
  ///
  /// Derived from table + sorted order ids (not wall clock), so a double tap
  /// cannot insert a second sale for the same open check.
  String get paymentSaleId {
    final ids = orders.map((o) => o.orderId).toList()..sort();
    final material = '$tableNumber:${ids.join(',')}';
    final digest =
        sha256.convert(utf8.encode(material)).toString().substring(0, 20);
    return 'sale_${tableNumber}_$digest';
  }

  /// Flattened line items across all rounds (ledger + bill detail).
  List<OrderItem> get allItems => [
        for (final order in orders) ...order.items,
      ];

  double get subtotal =>
      allItems.fold(0, (sum, item) => sum + item.lineTotal);

  int get itemCount =>
      allItems.fold(0, (sum, item) => sum + item.quantity);

  double gstAmount({double rate = 0.05}) => subtotal * rate;

  double finalTotal({double rate = 0.05}) =>
      subtotal + gstAmount(rate: rate);

  String formattedFinalTotal({double rate = 0.05}) =>
      CurrencyFormatter.format(finalTotal(rate: rate));

  DateTime get openedAt => orders.first.timestamp;

  DateTime? get billRequestedAt {
    DateTime? earliest;
    for (final order in orders) {
      final at = order.billRequestedAt ?? order.timestamp;
      if (earliest == null || at.isBefore(earliest)) earliest = at;
    }
    return earliest;
  }

  DateTime? get diningStartedAt {
    DateTime? earliest;
    for (final order in orders) {
      final at = order.diningStartedAt;
      if (at == null) continue;
      if (earliest == null || at.isBefore(earliest)) earliest = at;
    }
    return earliest;
  }

  String? get joinedNotes {
    final notes = orders
        .map((o) => o.notes)
        .whereType<String>()
        .where((n) => n.trim().isNotEmpty)
        .toList();
    if (notes.isEmpty) return null;
    return notes.join('; ');
  }

  /// Synthetic [OrderModel] for existing billing widgets (one check = one bill).
  OrderModel get billingView {
    assert(orders.isNotEmpty, 'billingView requires unpaid orders');
    final status = orders.last.orderStatus;
    return OrderModel(
      orderId: roundCount == 1
          ? orders.first.orderId
          : '$roundCount rounds',
      tableNumber: tableNumber,
      items: allItems,
      timestamp: openedAt,
      readyAt: orders.map((o) => o.readyAt).whereType<DateTime>().fold<DateTime?>(
            null,
            (prev, at) => prev == null || at.isAfter(prev) ? at : prev,
          ),
      diningStartedAt: diningStartedAt,
      billRequestedAt: billRequestedAt,
      notes: joinedNotes,
      orderStatus: status == OrderStatus.newOrder ? OrderStatus.ready : status,
    );
  }

  /// Immutable ledger [Sale] from this check (same lines the UI totals).
  Sale? toSale({
    required DateTime paidAt,
    required String paymentMethod,
    required double taxRate,
    String? saleId,
  }) {
    if (isEmpty) return null;
    final saleItems = <SaleItem>[
      for (final item in allItems)
        SaleItem(
          menuItemId: item.menuItemId,
          name: item.name,
          quantity: item.quantity,
          unitPrice: item.unitPrice,
          lineTotal: item.unitPrice * item.quantity,
        ),
    ];
    if (saleItems.isEmpty) return null;

    final taxAmount = subtotal * taxRate;
    return Sale(
      saleId: saleId ?? paymentSaleId,
      orderId: orders.map((o) => o.orderId).join(','),
      tableNumber: tableNumber,
      paidAt: paidAt,
      paidDate: Sale.formatPaidDate(paidAt),
      paymentMethod: paymentMethod,
      subtotal: subtotal,
      taxAmount: taxAmount,
      taxRate: taxRate,
      grandTotal: subtotal + taxAmount,
      itemCount: itemCount,
      lineCount: saleItems.length,
      notes: joinedNotes,
      items: saleItems,
    );
  }
}
