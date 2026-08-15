import 'package:flutter/material.dart';

import 'providers/order_provider.dart';
import 'screens/kitchen/kitchen_dashboard_screen.dart';
import 'services/network/server_config.dart';
import 'services/order_service.dart';
import 'widgets/auth/staff_auth_gate.dart';
import 'widgets/network/network_debug_banner.dart';
import 'widgets/network/server_connection_gate.dart';

/// Dedicated kitchen display application shell.
class KitchenApp extends StatefulWidget {
  const KitchenApp({super.key});

  @override
  State<KitchenApp> createState() => _KitchenAppState();
}

class _KitchenAppState extends State<KitchenApp> {
  late final OrderService _orderService;

  @override
  void initState() {
    super.initState();
    ServerConfig.prepareFloorClient();
    _orderService = OrderService.client(syncConfiguration: false);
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
        title: 'LabKOT Kitchen',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepOrange),
          useMaterial3: true,
        ),
        initialRoute: '/',
        routes: {
          '/': (_) => const ServerConnectionGate(
                child: StaffAuthGate(
                  appFlavor: 'kitchen',
                  localLogin: false,
                  title: 'Kitchen Sign In',
                  child: KitchenDashboardScreen(),
                ),
              ),
        },
        builder: (context, child) {
          return NetworkDebugShell(child: child ?? const SizedBox.shrink());
        },
      ),
    );
  }
}

