import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../services/network/network_sync_status.dart';
import '../../utils/date_time_formatter.dart';

/// Full LAN/sync diagnostics — only rendered in debug builds.
class NetworkDebugBanner extends StatelessWidget {
  const NetworkDebugBanner({super.key});

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) return const SizedBox.shrink();

    return ListenableBuilder(
      listenable: NetworkSyncStatus.instance,
      builder: (context, _) {
        final status = NetworkSyncStatus.instance;
        if (!status.showDebugBanner) return const SizedBox.shrink();

        final health = status.connectionHealth;
        final waiting = status.waitingForServer;
        final bg = switch (health) {
          ConnectionHealth.connected => Colors.green.shade800,
          ConnectionHealth.reconnecting => Colors.orange.shade800,
          ConnectionHealth.disconnected =>
            waiting ? Colors.orange.shade800 : Colors.red.shade800,
        };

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
                      Icon(_iconFor(health), color: Colors.white, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          waiting && health == ConnectionHealth.disconnected
                              ? 'WAITING FOR SERVER'
                              : health.label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Text(
                        _roleLabel(status.role),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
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
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                      ),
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

  IconData _iconFor(ConnectionHealth health) {
    switch (health) {
      case ConnectionHealth.connected:
        return Icons.cloud_done;
      case ConnectionHealth.reconnecting:
        return Icons.cloud_sync;
      case ConnectionHealth.disconnected:
        return Icons.cloud_off;
    }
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

/// Tiny status dot for debug builds only (unobtrusive).
class NetworkDebugStatusDot extends StatelessWidget {
  const NetworkDebugStatusDot({super.key});

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) return const SizedBox.shrink();

    return ListenableBuilder(
      listenable: NetworkSyncStatus.instance,
      builder: (context, _) {
        final status = NetworkSyncStatus.instance;
        if (!status.showDebugBanner) return const SizedBox.shrink();

        final color = switch (status.connectionHealth) {
          ConnectionHealth.connected => Colors.green,
          ConnectionHealth.reconnecting => Colors.orange,
          ConnectionHealth.disconnected => Colors.red,
        };

        return Tooltip(
          message:
              '${status.connectionHealth.label} • ${status.serverHost}:${status.serverPort}',
          child: Container(
            width: 10,
            height: 10,
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 1),
            ),
          ),
        );
      },
    );
  }
}

/// Wraps app content — debug banner in dev, production shows child only.
///
/// The large diagnostics panel is only useful on desktop during development.
/// On client apps (Waiter/Kitchen) the panel steals vertical space from the
/// operational UI, causing layout overflow on small Android phones. These apps
/// already have [NetworkDebugStatusDot] in the app bar for quick status at a
/// glance. The shell therefore only inserts the banner for the **master** role
/// (billing Counter) in debug builds.
class NetworkDebugShell extends StatelessWidget {
  const NetworkDebugShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) return child;

    return ListenableBuilder(
      listenable: NetworkSyncStatus.instance,
      builder: (context, _) {
        final role = NetworkSyncStatus.instance.role;
        // Only the Counter (master) shows the large banner; Waiter/Kitchen
        // (client) and test (local) skip it to preserve screen space.
        if (role != NetworkRole.master) return child;
        return Column(
          children: [
            const NetworkDebugBanner(),
            Expanded(child: child),
          ],
        );
      },
    );
  }
}
