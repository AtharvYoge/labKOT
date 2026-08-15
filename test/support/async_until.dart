import 'package:flutter_test/flutter_test.dart';

/// Polls [condition] until true or [timeout] elapses.
Future<void> waitUntil(
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 8),
  Duration interval = const Duration(milliseconds: 40),
  String? message,
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    if (condition()) return;
    await Future<void>.delayed(interval);
  }
  fail(message ?? 'Condition not met within $timeout');
}
