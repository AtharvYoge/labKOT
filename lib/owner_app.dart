import 'package:flutter/material.dart';

import 'screens/owner/owner_dashboard_page.dart';
import 'screens/owner/owner_shell.dart';
import 'services/configuration/configuration_service.dart';
import 'services/database/database_service.dart';
import 'runtime/runtime_bootstrap.dart';
import 'widgets/auth/staff_auth_gate.dart';
import 'widgets/network/network_debug_banner.dart';

/// LabKOT Owner — read-only ledger dashboard (no floor ops).
///
/// Run from `main_owner.dart`. Uses Configuration + SaleRepository / Runtime
/// analytics builders. Does not start the LAN order server or mutate orders.
class OwnerApp extends StatefulWidget {
  const OwnerApp({
    super.key,
    this.dataMode = OwnerDashboardDataMode.local,
  });

  final OwnerDashboardDataMode dataMode;

  @override
  State<OwnerApp> createState() => _OwnerAppState();
}

class _OwnerAppState extends State<OwnerApp> {
  late final Future<void> _boot = _initialize();

  Future<void> _initialize() async {
    RuntimeBootstrap.ensureInitialized();
    if (widget.dataMode == OwnerDashboardDataMode.local) {
      await DatabaseService.instance.database;
      await ConfigurationService.instance.initialize(isOwner: true);
    } else {
      await ConfigurationService.instance.initialize(isOwner: false);
      await ConfigurationService.instance.syncFromServer();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LabKOT Owner',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0F766E)),
        useMaterial3: true,
        visualDensity: VisualDensity.standard,
      ),
      home: FutureBuilder<void>(
        future: _boot,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError) {
            return Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Failed to start Owner Dashboard:\n${snapshot.error}',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            );
          }
          return StaffAuthGate(
            appFlavor: 'owner',
            localLogin: widget.dataMode == OwnerDashboardDataMode.local,
            title: 'Owner Sign In',
            child: OwnerShell(dataMode: widget.dataMode),
          );
        },
      ),
      builder: (context, child) {
        return NetworkDebugShell(child: child ?? const SizedBox.shrink());
      },
    );
  }
}
