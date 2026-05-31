import 'package:flutter/material.dart';

import 'providers/order_provider.dart';
import 'screens/billing/billing_counter_screen.dart';
import 'services/order_service.dart';
import 'widgets/network/network_debug_banner.dart';

/// Dedicated cashier application shell.
///
/// Run this app from `main_billing.dart` to open billing-only workflow.
class BillingApp extends StatefulWidget {
  const BillingApp({super.key});

  @override
  State<BillingApp> createState() => _BillingAppState();
}

class _BillingAppState extends State<BillingApp> {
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
        title: 'Restaurant POS - Billing Counter',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
          useMaterial3: true,
        ),
        initialRoute: '/',
        routes: {
          '/': (_) => const BillingCounterScreen(),
        },
        builder: (context, child) {
          return NetworkDebugShell(child: child ?? const SizedBox.shrink());
        },
      ),
    );
  }
}

/// Backward-compatible alias for earlier naming.
class BillingCounterApp extends BillingApp {
  const BillingCounterApp({super.key});
}
