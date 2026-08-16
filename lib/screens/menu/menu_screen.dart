import 'package:flutter/material.dart';

import '../../data/menu_data.dart';
import '../../models/menu_category.dart';
import '../../models/menu_item.dart';
import '../../models/restaurant_table.dart';
import '../../utils/menu_cart_builder.dart';
import '../../services/configuration/configuration_service.dart';
import '../../widgets/menu/menu_category_bar.dart';
import '../../widgets/menu/menu_item_card.dart';
import '../../widgets/menu/order_review_sheet.dart';

/// Waiter ordering screen for one table. Cart UI here; send logic uses [OrderProvider].
class MenuScreen extends StatefulWidget {
  const MenuScreen({
    super.key,
    required this.table,
    this.categories = MenuData.categories,
    this.menuItems = MenuData.items,
  });

  final RestaurantTable table;
  final List<MenuCategory> categories;
  final List<MenuItem> menuItems;

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  late String _selectedCategoryId;
  final Map<String, int> _quantities = {};

  @override
  void initState() {
    super.initState();
    _selectedCategoryId = widget.categories.first.id;
  }

  List<MenuItem> get _visibleItems => widget.menuItems
      .where((item) => item.categoryId == _selectedCategoryId)
      .toList();

  MenuCartSummary get _cart => MenuCartBuilder.build(
    menuItems: widget.menuItems,
    quantities: _quantities,
  );

  void _addItem(MenuItem item) {
    setState(() {
      _quantities[item.id] = (_quantities[item.id] ?? 0) + 1;
    });
  }

  void _decrementItem(MenuItem item) {
    final current = _quantities[item.id] ?? 0;
    if (current <= 1) {
      setState(() => _quantities.remove(item.id));
    } else {
      setState(() => _quantities[item.id] = current - 1);
    }
  }

  void _incrementItem(MenuItem item) {
    setState(() {
      _quantities[item.id] = (_quantities[item.id] ?? 0) + 1;
    });
  }

  void _viewOrder() {
    final cart = _cart;

    if (cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add items before sending an order.')),
      );
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return OrderReviewSheet(
          tableNumber: widget.table.number,
          summaryLines: cart.summaryLines,
          orderLines: cart.orderLines,
          onSent: () {
            setState(_quantities.clear);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '${ConfigurationService.instance.entities.label('order')} sent to ${ConfigurationService.instance.entities.label('kitchen').toLowerCase()}',
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = _cart;
    // Live entity labels + branding from Studio (Counter push).
    return ListenableBuilder(
      listenable: ConfigurationService.instance,
      builder: (context, _) {
        final tableLabel = ConfigurationService.instance.entities.label(
          'table',
        );
        final orderLabel = ConfigurationService.instance.entities.label(
          'order',
        );

        return Scaffold(
          appBar: AppBar(title: Text('$tableLabel ${widget.table.number}')),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  'Menu',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              MenuCategoryBar(
                categories: widget.categories,
                selectedCategoryId: _selectedCategoryId,
                onCategorySelected: (id) {
                  setState(() => _selectedCategoryId = id);
                },
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                  itemCount: _visibleItems.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = _visibleItems[index];
                    final quantity = _quantities[item.id] ?? 0;

                    return MenuItemCard(
                      item: item,
                      quantity: quantity,
                      onAdd: () => _addItem(item),
                      onIncrement: () => _incrementItem(item),
                      onDecrement: () => _decrementItem(item),
                    );
                  },
                ),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _viewOrder,
            icon: const Icon(Icons.receipt_long),
            label: Text(
              cart.totalItems > 0
                  ? 'View $orderLabel (${cart.totalItems})'
                  : 'View $orderLabel',
            ),
          ),
        );
      },
    );
  }
}
