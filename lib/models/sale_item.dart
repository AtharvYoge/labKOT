/// Immutable line on a completed financial sale (ledger, not operational).
class SaleItem {
  const SaleItem({
    required this.name,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
    this.id,
    this.saleId,
    this.menuItemId,
  }) : assert(quantity > 0, 'Quantity must be at least 1');

  final int? id;
  final String? saleId;
  final String? menuItemId;
  final String name;
  final int quantity;
  final double unitPrice;

  /// Snapshot of quantity × unitPrice at payment time.
  final double lineTotal;

  SaleItem copyWith({
    int? id,
    String? saleId,
    String? menuItemId,
    String? name,
    int? quantity,
    double? unitPrice,
    double? lineTotal,
  }) {
    return SaleItem(
      id: id ?? this.id,
      saleId: saleId ?? this.saleId,
      menuItemId: menuItemId ?? this.menuItemId,
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      unitPrice: unitPrice ?? this.unitPrice,
      lineTotal: lineTotal ?? this.lineTotal,
    );
  }

  Map<String, Object?> toMap(String saleId) {
    return {
      'sale_id': saleId,
      'menu_item_id': menuItemId,
      'name': name,
      'quantity': quantity,
      'unit_price': unitPrice,
      'line_total': lineTotal,
    };
  }

  Map<String, dynamic> toJson() => {
        'menu_item_id': menuItemId,
        'name': name,
        'quantity': quantity,
        'unit_price': unitPrice,
        'line_total': lineTotal,
      };

  factory SaleItem.fromJson(Map<String, dynamic> json) {
    return SaleItem(
      menuItemId: (json['menu_item_id'] ?? json['menuItemId']) as String?,
      name: json['name'] as String,
      quantity: (json['quantity'] as num).toInt(),
      unitPrice: ((json['unit_price'] ?? json['unitPrice']) as num).toDouble(),
      lineTotal: ((json['line_total'] ?? json['lineTotal']) as num).toDouble(),
    );
  }

  factory SaleItem.fromMap(Map<String, Object?> row) {
    return SaleItem(
      id: row['id'] as int?,
      saleId: row['sale_id'] as String?,
      menuItemId: row['menu_item_id'] as String?,
      name: row['name'] as String,
      quantity: row['quantity'] as int,
      unitPrice: (row['unit_price'] as num).toDouble(),
      lineTotal: (row['line_total'] as num).toDouble(),
    );
  }
}
