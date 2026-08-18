import 'package:flutter/material.dart';

import '../../models/restaurant_table.dart';
import '../../models/table_status.dart';
import '../../providers/order_provider.dart';
import '../../services/configuration/configuration_service.dart';
import '../../services/order_service.dart';

/// Reusable queue sheet for fast waiter actions (batch delivery flow).
///
/// Rebuilds in place when the order state changes so delivered items disappear
/// without closing the sheet — the operator can process multiple items in one
/// pass: Open → Deliver → Deliver → Deliver → Done.
class OperationalQueueSheet extends StatelessWidget {
  const OperationalQueueSheet({
    super.key,
    required this.title,
    required this.emptyMessage,
    required this.actionLabel,
    required this.tableFilter,
    required this.onTableAction,
  });

  final String title;
  final String emptyMessage;
  final String actionLabel;

  /// Returns the current live list of tables to display from the service.
  final List<RestaurantTable> Function(OrderService service) tableFilter;

  final void Function(OrderService service, RestaurantTable table)
  onTableAction;

  static Future<void> show(
    BuildContext context, {
    required String title,
    required String emptyMessage,
    required String actionLabel,
    required List<RestaurantTable> Function(OrderService service) tableFilter,
    required void Function(OrderService service, RestaurantTable table)
    onTableAction,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => OperationalQueueSheet(
        title: title,
        emptyMessage: emptyMessage,
        actionLabel: actionLabel,
        tableFilter: tableFilter,
        onTableAction: onTableAction,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final orderService = OrderProvider.of(context);

    return ListenableBuilder(
      listenable: orderService,
      builder: (context, _) {
        final tables = tableFilter(orderService);
        return OperationalQueueBody(
          title: title,
          emptyMessage: emptyMessage,
          actionLabel: actionLabel,
          tables: tables,
          onTableAction: (table) => onTableAction(orderService, table),
          onDone: () => Navigator.pop(context),
        );
      },
    );
  }
}

/// Presentational queue body with bounded/scrollable content.
///
/// Header and Done remain pinned while long queue rows scroll in between.
class OperationalQueueBody extends StatelessWidget {
  const OperationalQueueBody({
    super.key,
    required this.title,
    required this.emptyMessage,
    required this.actionLabel,
    required this.tables,
    required this.onTableAction,
    required this.onDone,
  });

  final String title;
  final String emptyMessage;
  final String actionLabel;
  final List<RestaurantTable> tables;
  final ValueChanged<RestaurantTable> onTableAction;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final maxHeight = screenHeight * 0.9;

    return SafeArea(
      child: SizedBox(
        height: maxHeight,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: tables.isEmpty
                    ? Align(
                        alignment: Alignment.topLeft,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Text(emptyMessage),
                        ),
                      )
                    : ListView.builder(
                        itemCount: tables.length,
                        itemBuilder: (context, index) {
                          final table = tables[index];
                          return Card(
                            key: ValueKey('queue_table_${table.number}'),
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: table.status.color,
                                child: Text(
                                  '${table.number}',
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                              title: Text(
                                '${ConfigurationService.instance.entities.label('table')} ${table.number}',
                              ),
                              subtitle: Text(table.status.label),
                              trailing: FilledButton(
                                onPressed: () => onTableAction(table),
                                child: Text(actionLabel),
                              ),
                            ),
                          );
                        },
                      ),
              ),
              TextButton(onPressed: onDone, child: const Text('Done')),
            ],
          ),
        ),
      ),
    );
  }
}
