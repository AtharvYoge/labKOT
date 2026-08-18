import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/widgets/menu/order_review_sheet.dart';

/// Layout hardening for the waiter order review (Android overflow fix).
///
/// OrderReviewSheet is now a full-screen Scaffold-based page pushed via
/// Navigator. These tests render it directly at various sizes — overflow
/// (RenderFlex "BOTTOM OVERFLOWED") is reported as a test exception.
void main() {
  List<String> buildLines(int count) => [
    for (var i = 1; i <= count; i++) '$i × Item $i — ₹${i * 10}.00',
  ];

  Future<void> openReview(WidgetTester tester, List<String> lines) async {
    await tester.pumpWidget(
      MaterialApp(
        home: OrderReviewSheet(
          tableNumber: 7,
          summaryLines: lines,
          orderLines: const [],
          onSent: () {},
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

  testWidgets('short order (5 items) renders fully without overflow', (
    tester,
  ) async {
    useSmallPhone(tester);
    final lines = buildLines(5);
    await openReview(tester, lines);

    expect(find.text('Table 7 — Order'), findsOneWidget);
    expect(find.text(lines.first), findsOneWidget);
    expect(find.text(lines.last), findsOneWidget);
    expect(find.text('Send to Kitchen'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('20 items on a small phone: no overflow, actions visible', (
    tester,
  ) async {
    useSmallPhone(tester);
    final lines = buildLines(20);
    await openReview(tester, lines);

    expect(tester.takeException(), isNull);
    expect(find.text('Send to Kitchen'), findsOneWidget);
  });

  testWidgets(
    '60 items: no overflow, bottom-most item reachable by scrolling',
    (tester) async {
      useSmallPhone(tester);
      final lines = buildLines(60);
      await openReview(tester, lines);

      expect(tester.takeException(), isNull);
      expect(find.text('Table 7 — Order'), findsOneWidget);
      expect(find.text('Send to Kitchen'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text(lines.last),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(lines.last), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('keyboard visible: long order still lays out without overflow', (
    tester,
  ) async {
    useSmallPhone(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    final lines = buildLines(40);
    await openReview(tester, lines);

    expect(tester.takeException(), isNull);
    expect(find.text('Send to Kitchen'), findsOneWidget);
  });

  testWidgets('larger device with 50+ items: no overflow', (tester) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final lines = buildLines(55);
    await openReview(tester, lines);

    expect(tester.takeException(), isNull);
    expect(find.text('Send to Kitchen'), findsOneWidget);
  });
}
