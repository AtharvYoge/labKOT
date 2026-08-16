import 'package:flutter/material.dart';

import 'providers/order_provider.dart';
import 'screens/counter/counter_shell.dart';
import 'services/order_service.dart';
import 'services/updates/counter_update_service.dart';
import 'widgets/auth/staff_auth_gate.dart';
import 'widgets/branding/labkot_loading.dart';
import 'widgets/network/network_debug_banner.dart';
import 'widgets/release/onboarding_gate.dart';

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
  void initState() {
    super.initState();
    // Windows release builds quietly poll for published installers.
    CounterUpdateService.instance.startAutoCheck();
  }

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
        home: LabkotBootGate(
          future: _orderService.initialized,
          caption: 'Starting Counter',
          child: const StaffAuthGate(
            appFlavor: 'counter',
            localLogin: true,
            title: 'Counter Sign In',
            child: OnboardingGate(child: CounterShell()),
          ),
        ),
        builder: (context, child) {
          return NetworkDebugShell(child: child ?? const SizedBox.shrink());
        },
      ),
    );
  }
}
