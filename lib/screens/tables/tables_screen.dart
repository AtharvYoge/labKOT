import 'package:flutter/material.dart';

import '../../models/restaurant_table.dart';
import '../../providers/order_provider.dart';
import '../../services/configuration/configuration_service.dart';
import '../../services/order_service.dart';
import '../../services/waiter_workflow.dart';
import '../../utils/grid_layout_helper.dart';
import '../../widgets/network/network_debug_banner.dart';
import '../../widgets/tables/operational_queue_sheet.dart';
import '../../widgets/tables/table_card.dart';
import '../menu/menu_screen.dart';

/// Waiter floor plan — live table colors synced with kitchen and billing.
class TablesScreen extends StatefulWidget {
  const TablesScreen({super.key, this.onTableTap});

  final void Function(RestaurantTable table)? onTableTap;

  @override
  State<TablesScreen> createState() => _TablesScreenState();
}

class _TablesScreenState extends State<TablesScreen> {
  OrderService? _orderService;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final service = OrderProvider.of(context);
    if (_orderService != service) {
      _orderService?.removeListener(_onOrderServiceChanged);
      _orderService = service;
      _orderService?.addListener(_onOrderServiceChanged);
    }
  }

  @override
  void dispose() {
    _orderService?.removeListener(_onOrderServiceChanged);
    super.dispose();
  }

  void _onOrderServiceChanged() {
    if (!mounted || _orderService == null) return;
    final notifications = _orderService!.consumeWaiterNotifications();
    if (notifications.isEmpty) return;
    final latest = notifications.last;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(latest.message),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final orderService = OrderProvider.of(context);

    return ListenableBuilder(
      listenable: orderService,
      builder: (context, _) {
        return _TablesView(
          orderService: orderService,
          tables: orderService.tables,
          onTableTap: widget.onTableTap,
        );
      },
    );
  }
}

class _TablesView extends StatelessWidget {
  const _TablesView({
    required this.orderService,
    required this.tables,
    this.onTableTap,
  });

  final OrderService orderService;
  final List<RestaurantTable> tables;
  final void Function(RestaurantTable table)? onTableTap;
  static const String _waiterId = 'waiter-1';

  @override
  Widget build(BuildContext context) {
    // Rebuild when Studio edits entity labels / waiter config on the Counter.
    return ListenableBuilder(
      listenable: ConfigurationService.instance,
      builder: (context, _) {
        final entities = ConfigurationService.instance.entities;
        final tableLabel = entities.label('table');
        final billLabel = entities.label('bill');
        return Scaffold(
          appBar: AppBar(
            title: Text('${tableLabel}s'),
            actions: const [NetworkDebugStatusDot(), SizedBox(width: 8)],
          ),
          body: LayoutBuilder(
            builder: (context, constraints) {
              final crossAxisCount = GridLayoutHelper.tableCrossAxisCount(
                constraints.maxWidth,
              );

              return GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  mainAxisExtent: 152,
                ),
                itemCount: tables.length,
                itemBuilder: (context, index) {
                  final table = tables[index];
                  return TableCard(
                    table: table,
                    onTap: () => _handleTableTap(context, table),
                  );
                },
              );
            },
          ),
          floatingActionButton: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              FloatingActionButton.extended(
                heroTag: 'foodReadyQueue',
                onPressed: () => _openFoodReadyQueue(context),
                icon: const Icon(Icons.fastfood),
                label: Text(
                  'Food Ready (${orderService.readyQueueForWaiter(_waiterId).length})',
                ),
              ),
              const SizedBox(height: 10),
              FloatingActionButton.extended(
                heroTag: 'billRequestQueue',
                onPressed: () => _openBillRequestQueue(context),
                icon: const Icon(Icons.receipt_long),
                label: Text(
                  '$billLabel Request (${orderService.billRequestQueueForWaiter(_waiterId).length})',
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _handleTableTap(BuildContext context, RestaurantTable table) {
    if (onTableTap != null) {
      onTableTap!(table);
      return;
    }

    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => MenuScreen(table: table)));
  }

  void _openFoodReadyQueue(BuildContext context) {
    final queue = orderService.readyQueueForWaiter(_waiterId);
    OperationalQueueSheet.show(
      context,
      title: 'Food Ready Queue',
      emptyMessage: 'No ready tables right now.',
      tables: queue,
      actionLabel: 'Mark Delivered',
      onTableAction: (table) {
        WaiterWorkflow.markFoodDelivered(orderService, table.number);
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${ConfigurationService.instance.entities.label('table')} ${table.number} marked as Dining',
            ),
          ),
        );
      },
    );
  }

  void _openBillRequestQueue(BuildContext context) {
    final queue = orderService.billRequestQueueForWaiter(_waiterId);
    OperationalQueueSheet.show(
      context,
      title:
          '${ConfigurationService.instance.entities.label('bill')} Request Queue',
      emptyMessage:
          'No dining ${ConfigurationService.instance.entities.label('table').toLowerCase()}s waiting to request bill.',
      tables: queue,
      actionLabel: 'Request Bill',
      onTableAction: (table) {
        WaiterWorkflow.markBillRequested(orderService, table.number);
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Bill requested for Table ${table.number}')),
        );
      },
    );
  }
}
