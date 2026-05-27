import 'package:flutter/material.dart';

import '../../data/default_tables_data.dart';
import '../../models/restaurant_table.dart';
import '../../utils/grid_layout_helper.dart';
import '../../widgets/tables/table_card.dart';
import '../kitchen/kitchen_dashboard_screen.dart';
import '../menu/menu_screen.dart';

/// Waiter home screen: table grid and navigation to menu / kitchen.
class TablesScreen extends StatelessWidget {
  const TablesScreen({
    super.key,
    this.tables = DefaultTablesData.tables,
    this.onTableTap,
  });

  final List<RestaurantTable> tables;
  final void Function(RestaurantTable table)? onTableTap;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tables'),
        actions: [
          IconButton(
            tooltip: 'Kitchen Dashboard',
            icon: const Icon(Icons.kitchen),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const KitchenDashboardScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final crossAxisCount =
              GridLayoutHelper.tableCrossAxisCount(constraints.maxWidth);

          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              mainAxisExtent: 152,
            ),
            itemCount: tables.length,
            itemBuilder: (context, index) {
              final table = tables[index];
              return TableCard(
                table: table,
                onTap: () => _handleTableTap(context, table),
              );
            },
          );
        },
      ),
    );
  }

  void _handleTableTap(BuildContext context, RestaurantTable table) {
    if (onTableTap != null) {
      onTableTap!(table);
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MenuScreen(table: table),
      ),
    );
  }
}
