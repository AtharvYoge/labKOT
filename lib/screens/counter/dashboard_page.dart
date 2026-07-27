import 'dart:async';

import 'package:flutter/material.dart';

import '../../providers/order_provider.dart';
import '../../services/network/network_sync_status.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/operations_snapshot.dart';
import '../../widgets/counter/dashboard/attention_panel.dart';
import '../../widgets/counter/dashboard/dashboard_header.dart';
import '../../widgets/counter/dashboard/kitchen_operations_panel.dart';
import '../../widgets/counter/dashboard/operations_kpi_card.dart';
import '../../widgets/counter/dashboard/pending_bills_summary.dart';
import '../../widgets/counter/dashboard/system_health_strip.dart';
import '../../widgets/counter/dashboard/table_status_panel.dart';

/// Live restaurant operations command center for LabKOT Counter.
///
/// Metrics are derived from current [OrderService] state only.
/// Historical "today's sales" is not shown — paid orders are deleted after
/// [completePayment] (see OperationsSnapshot docs / Step 2 report).
class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, this.onOpenBilling});

  /// Switches CounterShell to the Billing destination.
  final VoidCallback? onOpenBilling;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  Timer? _clockTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    // Refresh greeting/clock and kitchen wait labels without network polling.
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final orderService = OrderProvider.of(context);

    return ListenableBuilder(
      listenable: Listenable.merge([
        orderService,
        NetworkSyncStatus.instance,
      ]),
      builder: (context, _) {
        final snapshot = OperationsSnapshot.from(
          orderService,
          now: _now,
        );

        return LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 1200;
            final medium = constraints.maxWidth >= 900;

            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  sliver: SliverToBoxAdapter(
                    child: DashboardHeader(
                      now: snapshot.now,
                      systemOnline: snapshot.systemOnline,
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                  sliver: SliverToBoxAdapter(
                    child: _KpiRow(
                      snapshot: snapshot,
                      columns: wide
                          ? 4
                          : medium
                              ? 2
                              : 1,
                      onOpenBilling: widget.onOpenBilling,
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                  sliver: SliverToBoxAdapter(
                    child: wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 3,
                                child: TableStatusPanel(
                                  statusCounts: snapshot.statusCounts,
                                  totalTables: snapshot.totalTables,
                                  activeTables: snapshot.activeTables,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 2,
                                child: KitchenOperationsPanel(
                                  newCount: snapshot.kitchenNew,
                                  preparingCount: snapshot.kitchenPreparing,
                                  readyCount: snapshot.kitchenReady,
                                  longestWait: snapshot.longestKitchenWait,
                                ),
                              ),
                            ],
                          )
                        : Column(
                            children: [
                              TableStatusPanel(
                                statusCounts: snapshot.statusCounts,
                                totalTables: snapshot.totalTables,
                                activeTables: snapshot.activeTables,
                              ),
                              const SizedBox(height: 12),
                              KitchenOperationsPanel(
                                newCount: snapshot.kitchenNew,
                                preparingCount: snapshot.kitchenPreparing,
                                readyCount: snapshot.kitchenReady,
                                longestWait: snapshot.longestKitchenWait,
                              ),
                            ],
                          ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                  sliver: SliverToBoxAdapter(
                    child: medium
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: AttentionPanel(
                                  items: snapshot.attentionItems,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: PendingBillsSummary(
                                  pendingCount: snapshot.pendingBills,
                                  pendingAmount: snapshot.pendingAmount,
                                  oldestTable: snapshot.oldestBillingTable,
                                  onOpenBilling: widget.onOpenBilling,
                                ),
                              ),
                            ],
                          )
                        : Column(
                            children: [
                              AttentionPanel(items: snapshot.attentionItems),
                              const SizedBox(height: 12),
                              PendingBillsSummary(
                                pendingCount: snapshot.pendingBills,
                                pendingAmount: snapshot.pendingAmount,
                                oldestTable: snapshot.oldestBillingTable,
                                onOpenBilling: widget.onOpenBilling,
                              ),
                            ],
                          ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  sliver: SliverToBoxAdapter(
                    child: SystemHealthStrip(
                      systemOnline: snapshot.systemOnline,
                      connectedDevices: snapshot.connectedDevices,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _KpiRow extends StatelessWidget {
  const _KpiRow({
    required this.snapshot,
    required this.columns,
    this.onOpenBilling,
  });

  final OperationsSnapshot snapshot;
  final int columns;
  final VoidCallback? onOpenBilling;

  @override
  Widget build(BuildContext context) {
    final cards = [
      OperationsKpiCard(
        label: 'Active Orders',
        value: '${snapshot.activeOrders}',
        caption: 'Open tickets now',
        accent: Colors.deepOrange.shade700,
      ),
      OperationsKpiCard(
        label: 'Active Tables',
        value: '${snapshot.activeTables}',
        caption: 'of ${snapshot.totalTables} total',
        accent: Colors.teal.shade700,
      ),
      OperationsKpiCard(
        label: 'Pending Bills',
        value: '${snapshot.pendingBills}',
        caption: snapshot.pendingBills == 0 ? 'Queue clear' : 'Awaiting payment',
        accent: Colors.purple.shade700,
        onTap: onOpenBilling,
      ),
      OperationsKpiCard(
        label: 'Pending Amount',
        value: CurrencyFormatter.format(snapshot.pendingAmount),
        caption: 'Live billing queue',
        accent: Theme.of(context).colorScheme.primary,
        onTap: onOpenBilling,
      ),
    ];

    if (columns == 1) {
      return Column(
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            cards[i],
          ],
        ],
      );
    }

    return GridView.count(
      crossAxisCount: columns,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: columns >= 4 ? 2.4 : 2.1,
      children: cards,
    );
  }
}
