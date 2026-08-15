import '../models/order_item.dart';
import '../models/menu_item.dart';
import 'currency_formatter.dart';

/// Result of building a cart from menu selections (used by waiter / menu screen).
class MenuCartSummary {
  const MenuCartSummary({
    required this.orderLines,
    required this.summaryLines,
    required this.totalItems,
    required this.totalAmount,
  });

  final List<OrderItem> orderLines;
  final List<String> summaryLines;
  final int totalItems;
  final double totalAmount;

  bool get isEmpty => orderLines.isEmpty;
}

/// Converts selected menu quantities into [OrderItem] lines and display text.
class MenuCartBuilder {
  static MenuCartSummary build({
    required List<MenuItem> menuItems,
    required Map<String, int> quantities,
  }) {
    final orderLines = <OrderItem>[];
    final summaryLines = <String>[];
    var totalItems = 0;
    var totalAmount = 0.0;

    for (final item in menuItems) {
      final qty = quantities[item.id];
      if (qty == null || qty <= 0) continue;

      totalItems += qty;
      final line = OrderItem(
        menuItemId: item.id,
        categoryId: item.categoryId,
        name: item.name,
        quantity: qty,
        unitPrice: item.price,
      );
      totalAmount += line.lineTotal;
      orderLines.add(line);
      summaryLines.add(
        '${line.displayLabel} — ${CurrencyFormatter.format(line.lineTotal)}',
      );
    }

    return MenuCartSummary(
      orderLines: orderLines,
      summaryLines: summaryLines,
      totalItems: totalItems,
      totalAmount: totalAmount,
    );
  }
}
