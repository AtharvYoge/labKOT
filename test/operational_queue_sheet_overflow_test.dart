import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/restaurant_table.dart';
import 'package:restaurant_pos/models/table_status.dart';
import 'package:restaurant_pos/widgets/tables/operational_queue_sheet.dart';

void main() {
  List<RestaurantTable> buildTables(int count) => [
    for (var i = 1; i <= count; i++)
      RestaurantTable(
        id: i,
        number: i,
        seats: 4,
        status: i.isEven ? TableStatus.ready : TableStatus.dining,
      ),
  ];

  Future<void> pumpQueueBody(
    WidgetTester tester, {
    required List<RestaurantTable> tables,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OperationalQueueBody(
            title: 'Food Ready Queue',
            emptyMessage: 'No ready tables right now.',
            actionLabel: 'Mark Delivered',
            tables: tables,
            onTableAction: (_) {},
            onDone: () {},
          ),
        ),
      ),
    );
    await tester.pump();
  }

  void useSmallPhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  testWidgets('1 queue item: no overflow, header/action/done visible', (
    tester,
  ) async {
    useSmallPhone(tester);
    await pumpQueueBody(tester, tables: buildTables(1));

    expect(find.text('Food Ready Queue'), findsOneWidget);
    expect(find.text('Mark Delivered'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('10 queue items: no overflow, done remains accessible', (
    tester,
  ) async {
    useSmallPhone(tester);
    await pumpQueueBody(tester, tables: buildTables(10));

    expect(find.text('Food Ready Queue'), findsOneWidget);
    expect(find.text('Done').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('30 queue items: scroll works and last item reachable', (
    tester,
  ) async {
    useSmallPhone(tester);
    final tables = buildTables(30);
    await pumpQueueBody(tester, tables: tables);

    final lastRow = find.byKey(const ValueKey('queue_table_30'));
    await tester.scrollUntilVisible(
      lastRow,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(lastRow, findsOneWidget);
    expect(find.text('Done').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('55 queue items: no overflow with keyboard insets', (
    tester,
  ) async {
    useSmallPhone(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await pumpQueueBody(tester, tables: buildTables(55));

    expect(find.byType(ListView), findsOneWidget);
    expect(find.text('Done').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
