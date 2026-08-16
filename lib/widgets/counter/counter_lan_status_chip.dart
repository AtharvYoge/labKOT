import 'package:flutter/material.dart';

import '../../services/network/network_sync_status.dart';
import '../../services/network/server_config.dart';

/// Compact Online + LAN IP chip for the Windows Counter app bar.
class CounterLanStatusChip extends StatelessWidget {
  const CounterLanStatusChip({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NetworkSyncStatus.instance,
      builder: (context, _) {
        final status = NetworkSyncStatus.instance;
        final online = status.serverRunning;
        final ip = status.primaryLanIp;
        final label = online
            ? (ip == null || ip.isEmpty
                  ? 'Counter Online · no LAN IP'
                  : 'Counter Online · $ip:${ServerConfig.port}')
            : 'Counter Offline';
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Chip(
            avatar: Icon(
              Icons.circle,
              size: 12,
              color: online ? Colors.green : Colors.red,
            ),
            label: Text(label),
            visualDensity: VisualDensity.compact,
          ),
        );
      },
    );
  }
}
