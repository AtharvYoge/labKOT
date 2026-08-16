import 'dart:async';

import 'package:flutter/material.dart';

import '../../providers/order_provider.dart';
import '../../services/configuration/configuration_service.dart';
import '../../services/kitchen_workflow.dart';
import '../../services/network/network_debug_log.dart';
import '../../services/order_service.dart';
import '../../widgets/kitchen/kitchen_order_card.dart';
import '../../widgets/network/network_debug_banner.dart';

/// Kitchen display: live orders from [OrderService] with a ticking wait timer.
class KitchenDashboardScreen extends StatefulWidget {
  const KitchenDashboardScreen({super.key});

  @override
  State<KitchenDashboardScreen> createState() => _KitchenDashboardScreenState();
}

class _KitchenDashboardScreenState extends State<KitchenDashboardScreen> {
  Timer? _waitTimer;
  int _lastLoggedOrderCount = -1;

  @override
  void initState() {
    super.initState();
    // Rebuild every second so elapsed wait times stay current.
    _waitTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _waitTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final orderService = OrderProvider.of(context);

    return ListenableBuilder(
      listenable: orderService,
      builder: (context, _) {
        final orders = orderService.kitchenOrders;
        if (orders.length != _lastLoggedOrderCount) {
          _lastLoggedOrderCount = orders.length;
          NetworkDebugLog.ui(
            'Kitchen dashboard rebuilt — ${orders.length} active order(s)',
          );
        }
        return _KitchenDashboardView(
          orderService: orderService,
          now: DateTime.now(),
        );
      },
    );
  }
}

class _KitchenDashboardView extends StatelessWidget {
  const _KitchenDashboardView({required this.orderService, required this.now});

  final OrderService orderService;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final orders = orderService.kitchenOrders;

    // Rebuild when Studio edits entity labels / branding on the Counter.
    return ListenableBuilder(
      listenable: ConfigurationService.instance,
      builder: (context, _) {
        final kitchenLabel = ConfigurationService.instance.entities.label(
          'kitchen',
        );
        final orderLabel = ConfigurationService.instance.entities
            .label('order')
            .toLowerCase();

        return Scaffold(
          backgroundColor: const Color(0xFF1E1E1E),
          appBar: AppBar(
            backgroundColor: const Color(0xFF2D2D2D),
            foregroundColor: Colors.white,
            title: Text(
              '$kitchenLabel Dashboard',
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Center(
                  child: Text(
                    '${orders.length} active',
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ),
              const NetworkDebugStatusDot(),
              const SizedBox(width: 12),
            ],
          ),
          body: orders.isEmpty
              ? Center(
                  child: Text(
                    'No incoming ${orderLabel}s',
                    style: const TextStyle(color: Colors.white70, fontSize: 22),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: orders.length,
                  itemBuilder: (context, index) {
                    final order = orders[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: KitchenOrderCard(
                        order: order,
                        now: now,
                        onStatusChanged: (orderId, status) {
                          KitchenWorkflow.handleStatusChange(
                            orderService,
                            orderId,
                            status,
                          );
                        },
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}
