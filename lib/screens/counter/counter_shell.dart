import 'package:flutter/material.dart';

import '../../models/counter/counter_nav_destination.dart';
import '../../providers/order_provider.dart';
import '../../widgets/counter/counter_app_bar.dart';
import '../../widgets/counter/counter_sidebar.dart';
import 'billing_page.dart';
import 'dashboard_page.dart';
import 'reports_page.dart';
import 'sales_page.dart';
import 'settings_page.dart';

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

  static const double _desktopBreakpoint = 1000;
  static const double _tabletBreakpoint = 700;

  void _select(CounterNavDestination destination) {
    setState(() => _destination = destination);
    final scaffold = _scaffoldKey.currentState;
    if (scaffold?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final orderService = OrderProvider.of(context);

    return ListenableBuilder(
      listenable: orderService,
      builder: (context, _) {
        final billingCount = orderService.billingTables.length;

        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final useDrawer = width < _tabletBreakpoint;
            final extendedSidebar = width >= _desktopBreakpoint;
            final showSidebar = !useDrawer;

            return Scaffold(
              key: _scaffoldKey,
              drawer: useDrawer
                  ? Drawer(
                      child: CounterSidebar(
                        selected: _destination,
                        onDestinationSelected: _select,
                        extended: true,
                        billingBadgeCount: billingCount,
                      ),
                    )
                  : null,
              appBar: CounterAppBar(
                title: _destination.title,
                subtitle: 'LabKOT Counter',
                leading: useDrawer
                    ? IconButton(
                        icon: const Icon(Icons.menu),
                        onPressed: () =>
                            _scaffoldKey.currentState?.openDrawer(),
                      )
                    : null,
                actions: [
                  if (billingCount > 0 &&
                      _destination != CounterNavDestination.billing)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        avatar: const Icon(Icons.receipt_long, size: 18),
                        label: Text('$billingCount pending'),
                        onPressed: () =>
                            _select(CounterNavDestination.billing),
                      ),
                    ),
                  const SizedBox(width: 8),
                ],
              ),
              body: Row(
                children: [
                  if (showSidebar)
                    CounterSidebar(
                      selected: _destination,
                      onDestinationSelected: _select,
                      extended: extendedSidebar,
                      billingBadgeCount: billingCount,
                    ),
                  Expanded(child: _buildPage()),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPage() {
    switch (_destination) {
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
      case CounterNavDestination.settings:
        return const SettingsPage();
    }
  }
}
