import '../utils/currency_formatter.dart';
import 'order_item.dart';
import 'order_status.dart';

/// Main order data for the restaurant POS (waiter → kitchen → billing).
///
/// Holds everything needed to show an order on the waiter, kitchen,
/// and future billing / printer screens.
class OrderModel {
  const OrderModel({
    required this.orderId,
    required this.tableNumber,
    required this.items,
    required this.timestamp,
    this.readyAt,
    this.diningStartedAt,
    this.billRequestedAt,
    this.notes,
    this.orderStatus = OrderStatus.newOrder,
  }) : assert(items.length > 0, 'An order must have at least one item');

  /// Unique id for this order (used when updating status in [OrderService]).
  final String orderId;

  /// Which table placed the order.
  final int tableNumber;

  /// All menu items on this order, each with its own quantity.
  final List<OrderItem> items;

  /// Optional instructions, e.g. "no onions" or allergy info.
  final String? notes;

  /// When the order was created.
  final DateTime timestamp;

  /// When the kitchen first marked this order as ready.
  final DateTime? readyAt;

  /// When waiter marked food delivered and table started dining.
  final DateTime? diningStartedAt;

  /// When waiter requested bill from the table.
  final DateTime? billRequestedAt;

  /// Current step in the kitchen workflow (New → Preparing → Ready).
  final OrderStatus orderStatus;

  // --- Computed values (helpers) ---

  /// Sum of every line item (unitPrice × quantity).
  double get totalAmount =>
      items.fold(0, (sum, item) => sum + item.lineTotal);

  /// Total number of individual items (sum of all quantities).
  int get totalQuantity =>
      items.fold(0, (sum, item) => sum + item.quantity);

  /// True when there are no line items (should not happen if constructor assert passes).
  bool get isEmpty => items.isEmpty;

  /// True when the order is still waiting in the kitchen queue.
  bool get isNew => orderStatus == OrderStatus.newOrder;

  /// True when kitchen staff are actively making this order.
  bool get isPreparing => orderStatus == OrderStatus.preparing;

  /// True when the order is done and ready to serve.
  bool get isReady => orderStatus == OrderStatus.ready;

  /// Formatted total for receipts and billing (restaurant currency).
  String get formattedTotal => CurrencyFormatter.format(totalAmount);

  /// GST amount (default 5%). Numeric only — display via [formattedGst].
  double gstAmount({double rate = 0.05}) => totalAmount * rate;

  /// Final payable amount including GST. Numeric only — display via [formattedFinalTotal].
  double finalTotal({double rate = 0.05}) => totalAmount + gstAmount(rate: rate);

  /// Formatted GST for billing UI.
  String formattedGst({double rate = 0.05}) =>
      CurrencyFormatter.format(gstAmount(rate: rate));

  /// Formatted final total for billing UI.
  String formattedFinalTotal({double rate = 0.05}) =>
      CurrencyFormatter.format(finalTotal(rate: rate));

  /// How long guests have been dining, if dining has started.
  Duration? diningDuration(DateTime now) {
    final start = diningStartedAt;
    if (start == null) return null;
    return now.difference(start);
  }

  /// Human-readable table label for UI headers.
  String get tableLabel => 'Table $tableNumber';

  /// Used by kitchen list sorting (reuses status priority from extension).
  int get statusSortPriority => orderStatus.sortPriority;

  /// Returns a copy of this order with updated fields.
  OrderModel copyWith({
    String? orderId,
    int? tableNumber,
    List<OrderItem>? items,
    String? notes,
    DateTime? timestamp,
    DateTime? readyAt,
    DateTime? diningStartedAt,
    DateTime? billRequestedAt,
    OrderStatus? orderStatus,
  }) {
    return OrderModel(
      orderId: orderId ?? this.orderId,
      tableNumber: tableNumber ?? this.tableNumber,
      items: items ?? this.items,
      notes: notes ?? this.notes,
      timestamp: timestamp ?? this.timestamp,
      readyAt: readyAt ?? this.readyAt,
      diningStartedAt: diningStartedAt ?? this.diningStartedAt,
      billRequestedAt: billRequestedAt ?? this.billRequestedAt,
      orderStatus: orderStatus ?? this.orderStatus,
    );
  }

  /// Updates only the kitchen status (common action on kitchen dashboard).
  OrderModel withStatus(OrderStatus status) => copyWith(orderStatus: status);

  /// Builds a multi-line summary of items for debug logs or simple receipts.
  List<String> itemSummaryLines() {
    return items
        .map(
          (item) =>
              '${item.displayLabel} — ${CurrencyFormatter.format(item.lineTotal)}',
        )
        .toList();
  }

  @override
  String toString() {
    return 'OrderModel($orderId, $tableLabel, $totalQuantity items, $formattedTotal, ${orderStatus.label})';
  }
}
