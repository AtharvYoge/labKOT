import '../utils/currency_formatter.dart';

/// One line on an order (menu item name, how many, and price per unit).
///
/// Used inside [OrderModel.items]. Quantity must be at least 1.
class OrderItem {
  const OrderItem({
    required this.name,
    required this.quantity,
    required this.unitPrice,
    this.menuItemId,
  }) : assert(quantity > 0, 'Quantity must be at least 1');

  /// Optional link to menu catalog (useful for Firebase / billing later).
  final String? menuItemId;

  /// Display name shown on kitchen and receipt screens.
  final String name;

  /// How many of this item were ordered.
  final int quantity;

  /// Price for a single unit (before multiplying by quantity).
  final double unitPrice;

  /// Price for this line: unitPrice × quantity.
  double get lineTotal => unitPrice * quantity;

  /// Short text for lists, e.g. "Burger x2".
  String get displayLabel => '$name x$quantity';

  OrderItem copyWith({
    String? menuItemId,
    String? name,
    int? quantity,
    double? unitPrice,
  }) {
    return OrderItem(
      menuItemId: menuItemId ?? this.menuItemId,
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      unitPrice: unitPrice ?? this.unitPrice,
    );
  }

  /// Formatted line total for UI lists.
  String get formattedLineTotal => CurrencyFormatter.format(lineTotal);

  /// Formatted unit price for UI tables.
  String get formattedUnitPrice => CurrencyFormatter.format(unitPrice);

  @override
  String toString() =>
      'OrderItem($displayLabel, ${CurrencyFormatter.format(lineTotal)})';
}
