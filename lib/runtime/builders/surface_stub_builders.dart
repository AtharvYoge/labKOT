import 'package:flutter/widgets.dart';

import '../render_registry.dart';

/// Waiter / Counter builders — architecture stubs for future layout builders.
void registerWaiterBuilders(RenderRegistry registry) {
  // Intentional no-op widgets: Waiter UI stays unchanged this sprint.
  // IDs are registered so lookup + feature gates can be proven in tests.
  registry.register(
    'waiter.quickBill',
    (context, component) => const SizedBox.shrink(),
  );
  registry.register(
    'waiter.tableGrid',
    (context, component) => const SizedBox.shrink(),
  );
}

void registerCounterBuilders(RenderRegistry registry) {
  registry.register(
    'counter.sales',
    (context, component) => const SizedBox.shrink(),
  );
  registry.register(
    'counter.reports',
    (context, component) => const SizedBox.shrink(),
  );
}
