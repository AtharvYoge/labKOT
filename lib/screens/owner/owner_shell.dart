import 'package:flutter/material.dart';

import '../../services/configuration/configuration_service.dart';
import '../counter/reports_page.dart';
import '../counter/sales_page.dart';
import 'owner_dashboard_page.dart';

enum OwnerNavDestination { overview, sales, reports }

/// Read-only shell for restaurant owners — no billing/kitchen/studio writes.
class OwnerShell extends StatefulWidget {
  const OwnerShell({
    super.key,
    this.dataMode = OwnerDashboardDataMode.local,
  });

  final OwnerDashboardDataMode dataMode;

  @override
  State<OwnerShell> createState() => _OwnerShellState();
}

class _OwnerShellState extends State<OwnerShell> {
  OwnerNavDestination _destination = OwnerNavDestination.overview;

  @override
  Widget build(BuildContext context) {
    final config = ConfigurationService.instance;
    return ListenableBuilder(
      listenable: config,
      builder: (context, _) {
        final name = config.restaurant.name;
        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name.isEmpty ? 'Owner Dashboard' : name),
                Text(
                  'LabKOT Owner',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
          body: Row(
            children: [
              NavigationRail(
                selectedIndex: _destination.index,
                onDestinationSelected: (index) {
                  setState(() {
                    _destination = OwnerNavDestination.values[index];
                  });
                },
                labelType: NavigationRailLabelType.all,
                destinations: const [
                  NavigationRailDestination(
                    icon: Icon(Icons.dashboard_outlined),
                    selectedIcon: Icon(Icons.dashboard),
                    label: Text('Overview'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.point_of_sale_outlined),
                    selectedIcon: Icon(Icons.point_of_sale),
                    label: Text('Sales'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.analytics_outlined),
                    selectedIcon: Icon(Icons.analytics),
                    label: Text('Reports'),
                  ),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: _buildPage()),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPage() {
    switch (_destination) {
      case OwnerNavDestination.overview:
        return OwnerDashboardPage(mode: widget.dataMode);
      case OwnerNavDestination.sales:
        if (widget.dataMode == OwnerDashboardDataMode.remote) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Detailed Sales requires local ledger access. '
                'Use Overview for remote analytics, or run Owner on the master.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return const SalesPage();
      case OwnerNavDestination.reports:
        if (widget.dataMode == OwnerDashboardDataMode.remote) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Reports require local ledger access. '
                'Use Overview for remote analytics, or run Owner on the master.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return const ReportsPage();
    }
  }
}
