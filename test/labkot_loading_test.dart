import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/release/app_release_info.dart';
import 'package:restaurant_pos/widgets/branding/labkot_loading.dart';

void main() {
  testWidgets('LabKOT loading shows the mark without a spinner', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: LabkotLoading.screen(caption: 'Connecting to Counter'),
      ),
    );

    expect(find.text(AppReleaseInfo.productName), findsOneWidget);
    expect(find.text('Connecting to Counter'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(AppReleaseInfo.productName), findsOneWidget);
  });
}
