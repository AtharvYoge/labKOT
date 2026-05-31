import 'package:flutter/material.dart';

import '../../services/network/network_sync_status.dart';
import '../../utils/date_time_formatter.dart';

/// Temporary on-screen LAN/sync diagnostics (master + client apps).
class NetworkDebugBanner extends StatelessWidget {
  const NetworkDebugBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NetworkSyncStatus.instance,
      builder: (context, _) {
        final status = NetworkSyncStatus.instance;
        if (!status.showBanner) return const SizedBox.shrink();

        final connected = status.isConnected;
        final bg = connected ? Colors.green.shade800 : Colors.red.shade800;

        return Material(
          color: bg,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Icon(
                        connected ? Icons.cloud_done : Icons.cloud_off,
                        color: Colors.white,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          connected ? 'CONNECTED' : 'DISCONNECTED',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Text(
                        _roleLabel(status.role),
                        style: const TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Server ${status.serverHost}:${status.serverPort}',
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                  Text(
                    '${status.httpStatus.label} • ${status.websocketStatus.label}',
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                  if (status.role == NetworkRole.master)
                    Text(
                      'LAN server ${status.serverRunning ? "running" : "stopped"} • '
                      '${status.websocketClientCount} WS client(s)',
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  if (status.lastSyncAt != null)
                    Text(
                      'Last sync ${DateTimeFormatter.to12HourTime(status.lastSyncAt!)} • '
                      '${status.lastOrderCount} orders • ${status.lastTableCount} tables',
                      style: const TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                  if (status.lastError != null)
                    Text(
                      'Error: ${status.lastError}',
                      style: const TextStyle(color: Colors.white, fontSize: 11),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _roleLabel(NetworkRole role) {
    switch (role) {
      case NetworkRole.master:
        return 'MASTER';
      case NetworkRole.client:
        return 'CLIENT';
      case NetworkRole.local:
        return 'LOCAL';
    }
  }
}

/// Wraps app content with the debug banner at the top.
class NetworkDebugShell extends StatelessWidget {
  const NetworkDebugShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const NetworkDebugBanner(),
        Expanded(child: child),
      ],
    );
  }
}
