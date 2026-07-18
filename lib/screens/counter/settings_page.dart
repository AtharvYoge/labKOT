import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../services/network/network_sync_status.dart';
import '../../services/network/server_config.dart';

/// Counter settings — display-only operational info (no config mutations).
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NetworkSyncStatus.instance,
      builder: (context, _) {
        final status = NetworkSyncStatus.instance;

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'LabKOT Counter',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              'Billing master terminal — SQLite + LAN server',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 20),
            Card(
              child: Column(
                children: [
                  const ListTile(
                    leading: Icon(Icons.dns_outlined),
                    title: Text('LAN server'),
                    subtitle: Text('Port ${ServerConfig.port}'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(
                      status.serverRunning
                          ? Icons.check_circle
                          : Icons.pending,
                      color: status.serverRunning ? Colors.green : null,
                    ),
                    title: const Text('Server status'),
                    subtitle: Text(
                      status.serverRunning ? 'Running' : 'Starting / stopped',
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.devices),
                    title: const Text('WebSocket clients'),
                    subtitle: Text('${status.websocketClientCount} connected'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.lan_outlined),
                    title: const Text('Client connection mode'),
                    subtitle: Text(ServerConfig.deploymentDescription),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: const Text('Application'),
                    subtitle: Text(
                      kIsWeb
                          ? 'Web'
                          : defaultTargetPlatform.name,
                    ),
                  ),
                  const Divider(height: 1),
                  const ListTile(
                    leading: Icon(Icons.palette_outlined),
                    title: Text('Theme'),
                    subtitle: Text('Material 3 · Indigo (LabKOT Counter)'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Host/IP configuration is managed via ServerConfig in code. '
              'Runtime settings UI is Planned.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        );
      },
    );
  }
}
