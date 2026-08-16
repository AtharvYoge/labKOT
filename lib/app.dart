import 'package:flutter/material.dart';

import 'providers/order_provider.dart';
import 'screens/tables/tables_screen.dart';
import 'services/network/network_sync_status.dart';
import 'services/network/server_config.dart';
import 'services/order_service.dart';
import 'widgets/auth/staff_auth_gate.dart';
import 'widgets/network/network_debug_banner.dart';
import 'widgets/network/server_connection_gate.dart';

/// Root widget: creates shared services and starts on the tables (waiter) screen.
class WaiterApp extends StatefulWidget {
  const WaiterApp({super.key, this.orderService});

  final OrderService? orderService;

  @override
  State<WaiterApp> createState() => _WaiterAppState();
}

class _WaiterAppState extends State<WaiterApp> {
  late final OrderService _orderService;
  late final bool _ownsService;

  @override
  void initState() {
    super.initState();
    _ownsService = widget.orderService == null;
    if (_ownsService) {
      ServerConfig.prepareFloorClient();
      NetworkSyncStatus.instance.configure(
        role: NetworkRole.client,
        host: ServerConfig.host,
        port: ServerConfig.port,
      );
      NetworkSyncStatus.instance.setWaitingForServer(true);
    }
    _orderService = widget.orderService ?? OrderService.client();
  }

  @override
  void dispose() {
    if (_ownsService) {
      _orderService.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return OrderProvider(
      orderService: _orderService,
      child: MaterialApp(
        title: 'LabKOT Waiter',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
          useMaterial3: true,
        ),
        initialRoute: '/',
        routes: {
          '/': (_) => const ServerConnectionGate(
            child: StaffAuthGate(
              appFlavor: 'waiter',
              localLogin: false,
              title: 'Waiter Sign In',
              child: TablesScreen(),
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

/// Backward-compatible name used in earlier tests and app bootstrapping.
class RestaurantPosApp extends WaiterApp {
  const RestaurantPosApp({super.key, super.orderService});
}
