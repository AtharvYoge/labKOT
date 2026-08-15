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
    this.categoryId,
    this.courseId,
  }) : assert(quantity > 0, 'Quantity must be at least 1');

  /// Optional link to menu catalog (useful for Firebase / billing later).
  final String? menuItemId;

  /// Menu category id for kitchen print routing (e.g. `mains`, `drinks`).
  final String? categoryId;

  /// Dining course id for course-based KOT tickets (e.g. `appetizer`, `main`).
  /// When null, [PrinterPreferences.resolveCourseForItem] maps via category.
  final String? courseId;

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

  Map<String, dynamic> toJson() => {
        'name': name,
        'quantity': quantity,
        'unitPrice': unitPrice,
        'menuItemId': menuItemId,
        'categoryId': categoryId,
        'courseId': courseId,
      };

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    return OrderItem(
      name: json['name']?.toString() ?? '',
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      unitPrice: (json['unitPrice'] as num?)?.toDouble() ?? 0,
      menuItemId: json['menuItemId']?.toString(),
      categoryId: json['categoryId']?.toString(),
      courseId: json['courseId']?.toString(),
    );
  }

  OrderItem copyWith({
    String? menuItemId,
    String? categoryId,
    String? courseId,
    String? name,
    int? quantity,
    double? unitPrice,
    bool clearCategoryId = false,
    bool clearCourseId = false,
  }) {
    return OrderItem(
      menuItemId: menuItemId ?? this.menuItemId,
      categoryId: clearCategoryId ? null : (categoryId ?? this.categoryId),
      courseId: clearCourseId ? null : (courseId ?? this.courseId),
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
