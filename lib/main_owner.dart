import 'package:flutter/material.dart';

import 'owner_app.dart';
import 'screens/owner/owner_dashboard_page.dart';
import 'services/network/lan_endpoint_store.dart';

/// LabKOT Owner entry — ledger analytics via Runtime + SaleRepository.
///
/// Does not replace Counter / Waiter / Kitchen. For remote LAN analytics
/// against a running master, pass [OwnerDashboardDataMode.remote].
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const remote = bool.fromEnvironment('OWNER_REMOTE', defaultValue: false);
  if (remote) {
    await LanEndpointStore.instance.load();
  }
  runApp(
    OwnerApp(
      dataMode: remote
          ? OwnerDashboardDataMode.remote
          : OwnerDashboardDataMode.local,
    ),
  );
}
