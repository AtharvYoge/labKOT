import 'package:flutter/material.dart';

import '../models/restaurant_table.dart';
import '../models/table_status.dart';
import 'kitchen_dashboard_screen.dart';
import 'menu_screen.dart';

class TablesScreen extends StatelessWidget {
  const TablesScreen({
    super.key,
    this.tables = _defaultTables,
    this.onTableTap,
  });

  final List<RestaurantTable> tables;
  final void Function(RestaurantTable table)? onTableTap;

  static const List<RestaurantTable> _defaultTables = [
    RestaurantTable(id: 1, number: 1, seats: 2, status: TableStatus.free),
    RestaurantTable(id: 2, number: 2, seats: 2, status: TableStatus.occupied),
    RestaurantTable(id: 3, number: 3, seats: 4, status: TableStatus.free),
    RestaurantTable(id: 4, number: 4, seats: 4, status: TableStatus.reserved),
    RestaurantTable(id: 5, number: 5, seats: 4, status: TableStatus.occupied),
    RestaurantTable(id: 6, number: 6, seats: 6, status: TableStatus.free),
    RestaurantTable(id: 7, number: 7, seats: 6, status: TableStatus.free),
    RestaurantTable(id: 8, number: 8, seats: 8, status: TableStatus.reserved),
    RestaurantTable(id: 9, number: 9, seats: 2, status: TableStatus.occupied),
    RestaurantTable(id: 10, number: 10, seats: 4, status: TableStatus.free),
    RestaurantTable(id: 11, number: 11, seats: 4, status: TableStatus.free),
    RestaurantTable(id: 12, number: 12, seats: 6, status: TableStatus.occupied),
  ];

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
          final crossAxisCount = _crossAxisCountForWidth(constraints.maxWidth);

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
              return _TableCard(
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

  int _crossAxisCountForWidth(double width) {
    if (width >= 1200) return 6;
    if (width >= 900) return 5;
    if (width >= 600) return 4;
    return 3;
  }
}

class _TableCard extends StatelessWidget {
  const _TableCard({
    required this.table,
    required this.onTap,
  });

  final RestaurantTable table;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final statusColor = table.status.color;

    return Material(
      color: statusColor.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: statusColor, width: 2),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.max,
              children: [
                Icon(
                  Icons.table_restaurant,
                  size: 30,
                  color: statusColor,
                ),
                const SizedBox(height: 6),
                Text(
                  'Table ${table.number}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${table.seats} seats',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    table.status.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

}
