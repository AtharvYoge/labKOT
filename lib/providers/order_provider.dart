import 'package:flutter/material.dart';

import '../services/order_service.dart';

/// Provides [OrderService] to the widget tree so waiter and kitchen screens
/// share the same in-memory orders. UI rebuilds via [ListenableBuilder].
class OrderProvider extends InheritedNotifier<OrderService> {
  const OrderProvider({
    super.key,
    required OrderService orderService,
    required super.child,
  }) : super(notifier: orderService);

  static OrderService of(BuildContext context) {
    final provider = context
        .dependOnInheritedWidgetOfExactType<OrderProvider>();
    assert(
      provider != null,
      'OrderProvider not found. Wrap your app with OrderProvider.',
    );
    return provider!.notifier!;
  }

  /// Returns null when the tree has no operational OrderService (owner shell).
  static OrderService? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<OrderProvider>()
        ?.notifier;
  }
}
