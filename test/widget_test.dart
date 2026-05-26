import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:restaurant_pos/main.dart';
import 'package:restaurant_pos/models/restaurant_table.dart';
import 'package:restaurant_pos/models/table_status.dart';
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

  testWidgets('App launches tables screen', (WidgetTester tester) async {
    await tester.pumpWidget(const RestaurantPosApp());
    await tester.pumpAndSettle();

    expect(find.text('Tables'), findsOneWidget);
    expect(find.text('Table 1'), findsOneWidget);
  });
}
