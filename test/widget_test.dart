import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:restaurant_pos/main.dart';
import 'package:restaurant_pos/models/restaurant_table.dart';
import 'package:restaurant_pos/models/table_status.dart';
import 'package:restaurant_pos/models/menu_category.dart';
import 'package:restaurant_pos/models/menu_item.dart';
import 'package:restaurant_pos/models/kitchen_order.dart';
import 'package:restaurant_pos/models/kitchen_order_line.dart';
import 'package:restaurant_pos/screens/kitchen_dashboard_screen.dart';
import 'package:restaurant_pos/screens/menu_screen.dart';
import 'package:restaurant_pos/screens/tables_screen.dart';

void main() {
  testWidgets('Tables screen shows grid and handles tap', (WidgetTester tester) async {
    RestaurantTable? tappedTable;

    await tester.pumpWidget(
      MaterialApp(
        home: TablesScreen(
          tables: const [
            RestaurantTable(
              id: 1,
              number: 1,
              seats: 2,
              status: TableStatus.free,
            ),
          ],
          onTableTap: (table) => tappedTable = table,
        ),
      ),
    );

    expect(find.text('Table 1'), findsOneWidget);
    expect(find.text('Free'), findsOneWidget);

    await tester.tap(find.text('Table 1'));
    await tester.pump();

    expect(tappedTable?.number, 1);
  });

  testWidgets('Table tap opens menu screen', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: TablesScreen(
          tables: const [
            RestaurantTable(
              id: 1,
              number: 3,
              seats: 4,
              status: TableStatus.free,
            ),
          ],
        ),
      ),
    );

    await tester.tap(find.text('Table 3'));
    await tester.pumpAndSettle();

    expect(find.text('Table 3'), findsWidgets);
    expect(find.text('Starters'), findsOneWidget);
    expect(find.text('View Order'), findsOneWidget);
  });

  testWidgets('Add button shows quantity selector', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MenuScreen(
          table: const RestaurantTable(
            id: 1,
            number: 1,
            seats: 2,
            status: TableStatus.free,
          ),
          categories: const [
            MenuCategory(id: 'starters', name: 'Starters'),
          ],
          menuItems: const [
            MenuItem(
              id: 't1',
              categoryId: 'starters',
              name: 'Test Item',
              price: 9.99,
            ),
          ],
        ),
      ),
    );

    expect(find.text('Add'), findsOneWidget);

    await tester.tap(find.text('Add'));
    await tester.pump();

    expect(find.text('1'), findsOneWidget);
    expect(find.byIcon(Icons.remove), findsOneWidget);
    expect(find.byIcon(Icons.add), findsOneWidget);
  });

  testWidgets('Kitchen dashboard shows orders and updates status',
      (WidgetTester tester) async {
    final now = DateTime(2026, 5, 25, 14, 30);

    await tester.pumpWidget(
      MaterialApp(
        home: KitchenDashboardScreen(
          initialOrders: [
            KitchenOrder(
              id: 'k1',
              tableNumber: 4,
              createdAt: now,
              notes: 'No ice',
              items: const [
                KitchenOrderLine(name: 'Soup', quantity: 1),
              ],
            ),
          ],
        ),
      ),
    );

    expect(find.text('Table 4'), findsOneWidget);
    expect(find.text('Soup'), findsOneWidget);
    expect(find.text('No ice'), findsOneWidget);
    expect(find.text('New'), findsWidgets);

    await tester.tap(find.text('Preparing').last);
    await tester.pump();

    expect(find.text('Preparing'), findsWidgets);
  });

  testWidgets('App launches tables screen', (WidgetTester tester) async {
    await tester.pumpWidget(const RestaurantPosApp());
    await tester.pumpAndSettle();

    expect(find.text('Tables'), findsOneWidget);
    expect(find.text('Table 1'), findsOneWidget);
  });
}
