import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/widgets/counter/billing/billing_action_bar.dart';
import 'package:restaurant_pos/widgets/counter/billing/enter_submit_shortcut.dart';

/// Enter-to-complete-payment hardening for the Counter billing surface.
///
/// [EnterSubmitShortcut] is the exact widget BillingPage wraps around its
/// billing surface; its onSubmit delegates to the existing _confirmAndPay /
/// BillingWorkflowService.markPaid path. A full BillingPage widget test is not
/// practical here: OrderService always boots ConfigurationService + print
/// stores against SQLite, and widget tests with sqflite FFI race/hang under
/// TestWidgetsFlutterBinding (see the skip note in widget_test.dart). These
/// tests cover the keyboard wiring and the preserved tap flow without the DB.
void main() {
  group('EnterSubmitShortcut', () {
    Future<void> pumpShortcut(
      WidgetTester tester, {
      required Future<void> Function()? onSubmit,
      Widget? child,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EnterSubmitShortcut(
              onSubmit: onSubmit,
              child:
                  child ?? const Focus(autofocus: true, child: SizedBox.expand()),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('Enter and numpad Enter invoke the existing submit action', (
      tester,
    ) async {
      var calls = 0;
      await pumpShortcut(tester, onSubmit: () async => calls++);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(calls, 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.numpadEnter);
      expect(calls, 2);
    });

    testWidgets('Enter does nothing when no submit action is valid', (
      tester,
    ) async {
      await pumpShortcut(tester, onSubmit: null);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.numpadEnter);
      expect(tester.takeException(), isNull);

      // Same tree with a valid action: the keys work — the earlier silence
      // came from the disabled state, not broken wiring.
      var calls = 0;
      await pumpShortcut(tester, onSubmit: () async => calls++);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(calls, 1);
    });

    testWidgets('repeated Enter does not double-submit while in flight', (
      tester,
    ) async {
      var calls = 0;
      final gate = Completer<void>();
      await pumpShortcut(
        tester,
        onSubmit: () async {
          calls++;
          await gate.future;
        },
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.numpadEnter);
      expect(calls, 1);

      gate.complete();
      await tester.pump();

      // Next bill: a fresh Enter submits again.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(calls, 2);
    });

    testWidgets('Enter is ignored while typing in a text field', (
      tester,
    ) async {
      var calls = 0;
      await pumpShortcut(
        tester,
        onSubmit: () async => calls++,
        child: const Center(
          child: SizedBox(width: 300, child: TextField(maxLines: 3)),
        ),
      );

      await tester.tap(find.byType(TextField));
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(calls, 0);
    });
  });

  group('BillingActionBar (existing mouse/tap flow preserved)', () {
    testWidgets('tapping Mark Paid invokes the existing payment callback', (
      tester,
    ) async {
      var paid = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BillingActionBar(onPrint: () {}, onMarkPaid: () => paid++),
          ),
        ),
      );

      await tester.tap(find.text('Mark Paid'));
      expect(paid, 1);
    });

    testWidgets('Mark Paid is disabled while a payment is processing', (
      tester,
    ) async {
      var paid = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BillingActionBar(
              onPrint: () {},
              onMarkPaid: () => paid++,
              isPaying: true,
            ),
          ),
        ),
      );

      expect(find.text('Processing…'), findsOneWidget);
      await tester.tap(find.text('Processing…'), warnIfMissed: false);
      expect(paid, 0);
    });
  });
}
