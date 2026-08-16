import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/auth/staff_role.dart';
import '../../models/configuration/configuration_sections.dart';
import '../../models/counter/counter_nav_destination.dart';
import '../../providers/order_provider.dart';
import '../../services/auth/auth_session_service.dart';
import '../../services/configuration/configuration_service.dart';
import '../../services/network/network_sync_status.dart';
import '../../services/updates/counter_update_service.dart';
import '../../widgets/counter/counter_app_bar.dart';
import '../../widgets/counter/counter_lan_status_chip.dart';
import '../../widgets/counter/counter_sidebar.dart';
import 'billing_page.dart';
import 'dashboard_page.dart';
import 'reports_page.dart';
import 'sales_page.dart';
import 'settings_page.dart';
import 'studio_page.dart';

/// Desktop-first shell for LabKOT Counter.
///
/// - Desktop (≥1000px): persistent extended sidebar
/// - Tablet (700–999px): compact icon rail
/// - Narrow (<700px): drawer + menu button
class CounterShell extends StatefulWidget {
  const CounterShell({super.key});

  @override
  State<CounterShell> createState() => _CounterShellState();
}

class _CounterShellState extends State<CounterShell> {
  CounterNavDestination _destination = CounterNavDestination.billing;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _dismissedSetupBanner = false;

  static const double _desktopBreakpoint = 1000;
  static const double _tabletBreakpoint = 700;

  bool _allows(StaffPermission permission) =>
      AuthSessionService.instance.allows(permission);

  void _select(CounterNavDestination destination) {
    final features = ConfigurationService.instance.features;
    if (!destination.isEnabled(features, allowsPermission: _allows)) return;
    setState(() => _destination = destination);
    final scaffold = _scaffoldKey.currentState;
    if (scaffold?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final orderService = OrderProvider.of(context);
    final config = ConfigurationService.instance;
    final auth = AuthSessionService.instance;

    return ListenableBuilder(
      listenable: Listenable.merge([
        orderService,
        config,
        auth,
        NetworkSyncStatus.instance,
        CounterUpdateService.instance,
      ]),
      builder: (context, _) {
        final features = config.features;
        final counterLabel = config.entities.label('counter');
        final restaurantName = config.restaurant.displayName;
        final destination =
            _destination.isEnabled(features, allowsPermission: _allows)
            ? _destination
            : CounterNavDestination.billing;
        if (destination != _destination) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            setState(() => _destination = destination);
          });
        }
        final billingCount = orderService.billingTables.length;
        final sessionLabel = auth.isSignedIn ? ' · ${auth.displayName}' : '';

        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final useDrawer = width < _tabletBreakpoint;
            final extendedSidebar = width >= _desktopBreakpoint;
            final showSidebar = !useDrawer;
            final isWindows =
                !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
            final showSetupBanner =
                isWindows &&
                !_dismissedSetupBanner &&
                config.restaurant.name ==
                    RestaurantConfiguration.defaults().name;

            return Scaffold(
              key: _scaffoldKey,
              drawer: useDrawer
                  ? Drawer(
                      child: CounterSidebar(
                        selected: destination,
                        onDestinationSelected: _select,
                        extended: true,
                        billingBadgeCount: billingCount,
                      ),
                    )
                  : null,
              appBar: CounterAppBar(
                title: destination.title,
                subtitle: '$restaurantName $counterLabel$sessionLabel',
                leading: useDrawer
                    ? IconButton(
                        icon: const Icon(Icons.menu),
                        onPressed: () =>
                            _scaffoldKey.currentState?.openDrawer(),
                      )
                    : null,
                actions: [
                  if (isWindows &&
                      CounterUpdateService.instance.updateAvailable &&
                      destination != CounterNavDestination.settings)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        avatar: const Icon(Icons.system_update_alt, size: 18),
                        label: const Text('Update available'),
                        onPressed: () =>
                            _select(CounterNavDestination.settings),
                      ),
                    ),
                  if (isWindows) const CounterLanStatusChip(),
                  if (billingCount > 0 &&
                      destination != CounterNavDestination.billing)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        avatar: const Icon(Icons.receipt_long, size: 18),
                        label: Text('$billingCount pending'),
                        onPressed: () => _select(CounterNavDestination.billing),
                      ),
                    ),
                  const SizedBox(width: 8),
                ],
              ),
              body: Column(
                children: [
                  if (showSetupBanner)
                    MaterialBanner(
                      content: const Text(
                        'Set the restaurant name in Studio if needed. '
                        'Staff Connection (LAN IP and port 8765) is in Settings. '
                        'Waiter and Kitchen must use the same Wi‑Fi/LAN.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () =>
                              _select(CounterNavDestination.settings),
                          child: const Text('Open Settings'),
                        ),
                        TextButton(
                          onPressed: () =>
                              setState(() => _dismissedSetupBanner = true),
                          child: const Text('Dismiss'),
                        ),
                      ],
                    ),
                  Expanded(
                    child: Row(
                      children: [
                        if (showSidebar)
                          CounterSidebar(
                            selected: destination,
                            onDestinationSelected: _select,
                            extended: extendedSidebar,
                            billingBadgeCount: billingCount,
                          ),
                        Expanded(child: _buildPage(destination)),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPage(CounterNavDestination destination) {
    switch (destination) {
      case CounterNavDestination.dashboard:
        return DashboardPage(
          onOpenBilling: () => _select(CounterNavDestination.billing),
        );
      case CounterNavDestination.billing:
        return const BillingPage();
      case CounterNavDestination.sales:
        return const SalesPage();
      case CounterNavDestination.reports:
        return const ReportsPage();
      case CounterNavDestination.studio:
        return const StudioPage();
      case CounterNavDestination.settings:
        return const SettingsPage();
    }
  }
}
