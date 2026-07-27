import 'package:flutter/material.dart';

import '../../models/order_model.dart';
import '../../models/table_status.dart';
import '../../providers/order_provider.dart';
import '../../utils/currency_formatter.dart';
import '../../widgets/counter/dashboard_stat_card.dart';

/// Floor overview for the cashier — read-only metrics from [OrderService].
class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key, this.onOpenBilling});

  /// Optional jump to the Billing destination in the shell.
  final VoidCallback? onOpenBilling;

  @override
  Widget build(BuildContext context) {
    final orderService = OrderProvider.of(context);

    return ListenableBuilder(
      listenable: orderService,
      builder: (context, _) {
        final tables = orderService.tables;
        final billing = orderService.billingTables;
        final activeOrders = orderService.orders;
        final available = tables
            .where((t) => t.status == TableStatus.available)
            .length;
        final occupiedish = tables.length - available;
        final pendingTotal = billing
            .map((t) => orderService.activeOrderForTable(t.number))
            .whereType<OrderModel>()
            .fold(0.0, (sum, o) => sum + o.finalTotal());

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              sliver: SliverToBoxAdapter(
                child: Text(
                  'Restaurant overview',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 320,
                  mainAxisExtent: 112,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                delegate: SliverChildListDelegate([
                  DashboardStatCard(
                    label: 'Pending bills',
                    value: '${billing.length}',
                    icon: Icons.receipt_long,
                    accent: Colors.purple,
                  ),
                  DashboardStatCard(
                    label: 'Pending total',
                    value: CurrencyFormatter.format(pendingTotal),
                    icon: Icons.attach_money,
                    accent: Theme.of(context).colorScheme.primary,
                  ),
                  DashboardStatCard(
                    label: 'Active orders',
                    value: '${activeOrders.length}',
                    icon: Icons.restaurant_menu,
                    accent: Colors.deepOrange,
                  ),
                  DashboardStatCard(
                    label: 'Tables in use',
                    value: '$occupiedish / ${tables.length}',
                    icon: Icons.table_restaurant,
                    accent: Colors.teal,
                  ),
                ]),
              ),
            ),
            if (billing.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                sliver: SliverToBoxAdapter(
                  child: Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.purple.shade100,
                        foregroundColor: Colors.purple.shade800,
                        child: Text('${billing.length}'),
                      ),
                      title: const Text('Bills waiting at counter'),
                      subtitle: Text(
                        billing
                            .map((t) => 'Table ${t.number}')
                            .join(' · '),
                      ),
                      trailing: onOpenBilling == null
                          ? null
                          : FilledButton(
                              onPressed: onOpenBilling,
                              child: const Text('Open Billing'),
                            ),
                    ),
                  ),
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              sliver: SliverToBoxAdapter(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Table status',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: TableStatus.values.map((status) {
                            final count = tables
                                .where((t) => t.status == status)
                                .length;
                            return Chip(
                              avatar: CircleAvatar(
                                backgroundColor: status.color,
                                radius: 6,
                              ),
                              label: Text('${status.label}: $count'),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
