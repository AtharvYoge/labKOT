import 'package:flutter/material.dart';

import 'providers/order_provider.dart';
import 'screens/counter/counter_shell.dart';
import 'services/order_service.dart';
import 'widgets/network/network_debug_banner.dart';

/// LabKOT Counter — desktop-first billing master shell.
///
/// Run from `main_billing.dart`. Owns SQLite + LAN server via
/// [OrderService.master]. UI only; networking and workflows unchanged.
class CounterApp extends StatefulWidget {
  const CounterApp({super.key});

  @override
  State<CounterApp> createState() => _CounterAppState();
}

class _CounterAppState extends State<CounterApp> {
  final OrderService _orderService = OrderService.master();

  @override
  void dispose() {
    _orderService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return OrderProvider(
      orderService: _orderService,
      child: MaterialApp(
        title: 'LabKOT Counter',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
          useMaterial3: true,
          visualDensity: VisualDensity.standard,
        ),
        home: const CounterShell(),
        builder: (context, child) {
          return NetworkDebugShell(child: child ?? const SizedBox.shrink());
        },
      ),
    );
  }
}

/// Backward-compatible alias — previous name for the billing master app.
class BillingApp extends CounterApp {
  const BillingApp({super.key});
}

/// Backward-compatible alias for earlier naming.
class BillingCounterApp extends CounterApp {
  const BillingCounterApp({super.key});
}
