import 'sale_item.dart';

/// Immutable completed-sale ledger record.
///
/// Created at payment time and never mutated by operational order cleanup.
/// Monetary fields are snapshots (subtotal / tax / grand total) so historical
/// reports stay accurate if tax settings change later.
class Sale {
  const Sale({
    required this.saleId,
    required this.tableNumber,
    required this.paidAt,
    required this.paidDate,
    required this.paymentMethod,
    required this.subtotal,
    required this.taxAmount,
    required this.taxRate,
    required this.grandTotal,
    required this.itemCount,
    required this.lineCount,
    required this.items,
    this.orderId,
    this.currencyCode = 'INR',
    this.notes,
    this.status = 'completed',
    this.discountAmount = 0,
    this.tipAmount = 0,
    this.createdAt,
  });

  final String saleId;

  /// Original operational order id (order row may already be deleted).
  final String? orderId;

  final int tableNumber;

  /// Exact payment instant.
  final DateTime paidAt;

  /// Local calendar day `YYYY-MM-DD` for daily/calendar queries.
  final String paidDate;

  /// Stored as enum name string (cash / card / upi / future).
  final String paymentMethod;

  final double subtotal;
  final double taxAmount;

  /// Tax rate applied at payment (e.g. 0.05).
  final double taxRate;

  final double grandTotal;

  /// Sum of quantities across lines.
  final int itemCount;

  /// Number of sale_items rows.
  final int lineCount;

  final String currencyCode;
  final String? notes;

  /// `completed` today; reserved for future refund/void flows.
  final String status;

  /// Reserved for future discounts (always 0 today).
  final double discountAmount;

  /// Reserved for future tips (always 0 today).
  final double tipAmount;

  final DateTime? createdAt;
  final List<SaleItem> items;

  Sale copyWith({
    String? saleId,
    String? orderId,
    int? tableNumber,
    DateTime? paidAt,
    String? paidDate,
    String? paymentMethod,
    double? subtotal,
    double? taxAmount,
    double? taxRate,
    double? grandTotal,
    int? itemCount,
    int? lineCount,
    String? currencyCode,
    String? notes,
    String? status,
    double? discountAmount,
    double? tipAmount,
    DateTime? createdAt,
    List<SaleItem>? items,
  }) {
    return Sale(
      saleId: saleId ?? this.saleId,
      orderId: orderId ?? this.orderId,
      tableNumber: tableNumber ?? this.tableNumber,
      paidAt: paidAt ?? this.paidAt,
      paidDate: paidDate ?? this.paidDate,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      subtotal: subtotal ?? this.subtotal,
      taxAmount: taxAmount ?? this.taxAmount,
      taxRate: taxRate ?? this.taxRate,
      grandTotal: grandTotal ?? this.grandTotal,
      itemCount: itemCount ?? this.itemCount,
      lineCount: lineCount ?? this.lineCount,
      currencyCode: currencyCode ?? this.currencyCode,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      discountAmount: discountAmount ?? this.discountAmount,
      tipAmount: tipAmount ?? this.tipAmount,
      createdAt: createdAt ?? this.createdAt,
      items: items ?? this.items,
    );
  }

  Map<String, Object?> toMap() {
    final created = createdAt ?? paidAt;
    return {
      'sale_id': saleId,
      'order_id': orderId,
      'table_number': tableNumber,
      'paid_at': paidAt.millisecondsSinceEpoch,
      'paid_date': paidDate,
      'payment_method': paymentMethod,
      'subtotal': subtotal,
      'tax_amount': taxAmount,
      'tax_rate': taxRate,
      'grand_total': grandTotal,
      'item_count': itemCount,
      'line_count': lineCount,
      'currency_code': currencyCode,
      'notes': notes,
      'status': status,
      'discount_amount': discountAmount,
      'tip_amount': tipAmount,
      'created_at': created.millisecondsSinceEpoch,
    };
  }

  /// Cloud backup / export JSON (same fields as [toMap] + nested items).
  Map<String, dynamic> toJson() => {
        ...toMap(),
        'items': [for (final item in items) item.toJson()],
      };

  factory Sale.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final items = <SaleItem>[];
    if (rawItems is List) {
      for (final entry in rawItems) {
        if (entry is Map<String, dynamic>) {
          items.add(SaleItem.fromJson(entry));
        } else if (entry is Map) {
          items.add(SaleItem.fromJson(Map<String, dynamic>.from(entry)));
        }
      }
    }
    return Sale.fromMap(
      {
        'sale_id': json['sale_id'] ?? json['saleId'],
        'order_id': json['order_id'] ?? json['orderId'],
        'table_number': json['table_number'] ?? json['tableNumber'],
        'paid_at': json['paid_at'] ?? json['paidAt'],
        'paid_date': json['paid_date'] ?? json['paidDate'],
        'payment_method': json['payment_method'] ?? json['paymentMethod'],
        'subtotal': json['subtotal'],
        'tax_amount': json['tax_amount'] ?? json['taxAmount'],
        'tax_rate': json['tax_rate'] ?? json['taxRate'],
        'grand_total': json['grand_total'] ?? json['grandTotal'],
        'item_count': json['item_count'] ?? json['itemCount'],
        'line_count': json['line_count'] ?? json['lineCount'],
        'currency_code': json['currency_code'] ?? json['currencyCode'],
        'notes': json['notes'],
        'status': json['status'],
        'discount_amount': json['discount_amount'] ?? json['discountAmount'],
        'tip_amount': json['tip_amount'] ?? json['tipAmount'],
        'created_at': json['created_at'] ?? json['createdAt'],
      },
      items: items,
    );
  }

  factory Sale.fromMap(
    Map<String, Object?> row, {
    List<SaleItem> items = const [],
  }) {
    return Sale(
      saleId: row['sale_id'] as String,
      orderId: row['order_id'] as String?,
      tableNumber: row['table_number'] as int,
      paidAt: DateTime.fromMillisecondsSinceEpoch(row['paid_at'] as int),
      paidDate: row['paid_date'] as String,
      paymentMethod: row['payment_method'] as String,
      subtotal: (row['subtotal'] as num).toDouble(),
      taxAmount: (row['tax_amount'] as num).toDouble(),
      taxRate: (row['tax_rate'] as num).toDouble(),
      grandTotal: (row['grand_total'] as num).toDouble(),
      itemCount: row['item_count'] as int,
      lineCount: row['line_count'] as int,
      currencyCode: (row['currency_code'] as String?) ?? 'INR',
      notes: row['notes'] as String?,
      status: (row['status'] as String?) ?? 'completed',
      discountAmount: (row['discount_amount'] as num?)?.toDouble() ?? 0,
      tipAmount: (row['tip_amount'] as num?)?.toDouble() ?? 0,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
      items: items,
    );
  }

  /// Calendar day key in local time: `YYYY-MM-DD`.
  static String formatPaidDate(DateTime paidAt) {
    final y = paidAt.year.toString().padLeft(4, '0');
    final m = paidAt.month.toString().padLeft(2, '0');
    final d = paidAt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}
