import 'package:flutter/material.dart';

import '../../services/network/network_sync_status.dart';
import '../../services/order_service.dart';
import '../../providers/order_provider.dart';

/// Shows a friendly waiting UI until the billing master is reachable (clients only).
class ServerConnectionGate extends StatelessWidget {
  const ServerConnectionGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NetworkSyncStatus.instance,
      builder: (context, _) {
        final orderService = OrderProvider.of(context);
        if (_shouldShowContent(orderService)) {
          return child;
        }
        return _WaitingForBillingView(
          status: NetworkSyncStatus.instance,
        );
      },
    );
  }

  bool _shouldShowContent(OrderService orderService) {
    final status = NetworkSyncStatus.instance;
    if (status.role != NetworkRole.client) return true;

    // Once floor data is loaded, keep UI visible during brief WS reconnects.
    if (orderService.tables.isNotEmpty) return true;

    if (status.waitingForServer) return false;

    return status.connectionHealth != ConnectionHealth.disconnected;
  }
}

class _WaitingForBillingView extends StatelessWidget {
  const _WaitingForBillingView({required this.status});

  final NetworkSyncStatus status;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 24),
              const Text(
                'Waiting for Billing Server...',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                'Start the billing app first on the master terminal.\n'
                'Retrying connection to ${status.serverHost}:${status.serverPort}',
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
              if (status.connectionAttemptCount > 0) ...[
                const SizedBox(height: 8),
                Text(
                  'Attempt ${status.connectionAttemptCount}',
                  style: const TextStyle(fontSize: 13),
                ),
              ],
              if (status.lastError != null) ...[
                const SizedBox(height: 16),
                Text(
                  status.lastError!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
