import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:restaurant_pos/app.dart';
import 'package:restaurant_pos/models/order_item.dart';
import 'package:restaurant_pos/models/order_status.dart';
import 'package:restaurant_pos/models/menu_category.dart';
import 'package:restaurant_pos/models/menu_item.dart';
import 'package:restaurant_pos/models/restaurant_table.dart';
import 'package:restaurant_pos/models/table_status.dart';
import 'package:restaurant_pos/providers/order_provider.dart';
import 'package:restaurant_pos/screens/kitchen/kitchen_dashboard_screen.dart';
import 'package:restaurant_pos/screens/menu/menu_screen.dart';
import 'package:restaurant_pos/screens/tables/tables_screen.dart';
import 'package:restaurant_pos/services/order_service.dart';

Widget wrapWithOrders({
  required Widget child,
  required OrderService orderService,
}) {
  return OrderProvider(
    orderService: orderService,
    child: MaterialApp(home: child),
  );
}

void main() {
  Future<OrderService> createTestService() async {
    final service = OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;
    return service;
  }

  testWidgets('Tables screen shows grid and handles tap', (WidgetTester tester) async {
    final orderService = await createTestService();
    RestaurantTable? tappedTable;

    await tester.pumpWidget(
      wrapWithOrders(
        orderService: orderService,
        child: TablesScreen(
          onTableTap: (table) => tappedTable = table,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Table 1'), findsOneWidget);
    expect(find.text('Available'), findsWidgets);

    await tester.tap(find.text('Table 1'));
    await tester.pump();

    expect(tappedTable?.number, 1);
    orderService.dispose();
  });

  testWidgets('Table tap opens menu screen', (WidgetTester tester) async {
    final orderService = await createTestService();
    await tester.pumpWidget(
      wrapWithOrders(
        orderService: orderService,
        child: const TablesScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Table 3'));
    await tester.pumpAndSettle();

    expect(find.text('Table 3'), findsWidgets);
    expect(find.text('Starters'), findsOneWidget);
    expect(find.text('View Order'), findsOneWidget);
    orderService.dispose();
  });

  testWidgets('Add button shows quantity selector', (WidgetTester tester) async {
    final orderService = await createTestService();
    await tester.pumpWidget(
      wrapWithOrders(
        orderService: orderService,
        child: MenuScreen(
          table: const RestaurantTable(
            id: 1,
            number: 1,
            seats: 2,
            status: TableStatus.available,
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
    await tester.pumpAndSettle();

    expect(find.text('Add'), findsOneWidget);

    await tester.tap(find.text('Add'));
    await tester.pump();

    expect(find.text('1'), findsOneWidget);
    expect(find.byIcon(Icons.remove), findsOneWidget);
    expect(find.byIcon(Icons.add), findsOneWidget);
    orderService.dispose();
  });

  testWidgets('Waiter can send order and kitchen sees it',
      (WidgetTester tester) async {
    final orderService = await createTestService();

    await tester.pumpWidget(
      wrapWithOrders(
        orderService: orderService,
        child: MenuScreen(
          table: const RestaurantTable(
            id: 1,
            number: 4,
            seats: 2,
            status: TableStatus.available,
          ),
          categories: const [
            MenuCategory(id: 'starters', name: 'Starters'),
          ],
          menuItems: const [
            MenuItem(
              id: 't1',
              categoryId: 'starters',
              name: 'Soup',
              price: 5.00,
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add'));
    await tester.pump();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send to Kitchen'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      wrapWithOrders(
        orderService: orderService,
        child: const KitchenDashboardScreen(),
      ),
    );

    expect(find.text('Table 4'), findsOneWidget);
    expect(find.text('Soup'), findsOneWidget);
    expect(find.text('New'), findsWidgets);
    expect(orderService.statusForTable(4), TableStatus.occupied);
    orderService.dispose();
  });

  testWidgets('Kitchen status updates sync table colors on waiter screen',
      (WidgetTester tester) async {
    final orderService = await createTestService();
    await orderService.addOrder(
      tableNumber: 2,
      items: const [OrderItem(name: 'Tea', quantity: 1, unitPrice: 3)],
    );
    final orderId = orderService.orders.first.orderId;

    await tester.pumpWidget(
      wrapWithOrders(
        orderService: orderService,
        child: const TablesScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Occupied'), findsWidgets);

    await orderService.updateKitchenStatus(orderId, OrderStatus.preparing);
    await tester.pump();

    expect(find.text('Preparing'), findsWidgets);
    expect(orderService.statusForTable(2), TableStatus.preparing);
    orderService.dispose();
  });

  testWidgets('Kitchen dashboard updates status via service',
      (WidgetTester tester) async {
    final orderService = await createTestService();
    await orderService.addOrder(
      tableNumber: 4,
      items: const [
        OrderItem(name: 'Soup', quantity: 1, unitPrice: 5.0),
      ],
      notes: 'No ice',
    );

    await tester.pumpWidget(
      wrapWithOrders(
        orderService: orderService,
        child: const KitchenDashboardScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Table 4'), findsOneWidget);
    expect(find.text('No ice'), findsOneWidget);

    await tester.tap(find.text('Preparing').last);
    await tester.pump();

    expect(orderService.orders.first.orderStatus, OrderStatus.preparing);
    expect(find.text('Preparing'), findsWidgets);
    expect(find.textContaining('Waiting'), findsWidgets);
    orderService.dispose();
  });

  testWidgets('App launches tables screen', (WidgetTester tester) async {
    final orderService = await createTestService();
    await tester.pumpWidget(RestaurantPosApp(orderService: orderService));
    await tester.pumpAndSettle();

    expect(find.text('Tables'), findsOneWidget);
    expect(find.text('Table 1'), findsOneWidget);
    orderService.dispose();
  });
}
