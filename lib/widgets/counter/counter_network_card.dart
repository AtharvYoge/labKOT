import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/database/database_service.dart';
import '../../services/network/counter_http_probe.dart';
import '../../services/network/lan_beacon.dart';
import '../../services/network/local_server_service.dart';
import '../../services/network/network_sync_status.dart';
import '../../services/network/server_config.dart';
import '../../services/network/websocket_service.dart';

/// Staff connection + health for LabKOT Counter Settings.
class CounterNetworkCard extends StatefulWidget {
  const CounterNetworkCard({super.key});

  @override
  State<CounterNetworkCard> createState() => _CounterNetworkCardState();
}

class _CounterNetworkCardState extends State<CounterNetworkCard> {
  bool _busy = false;
  String? _probeHint;

  String? get _ip => NetworkSyncStatus.instance.primaryLanIp;

  Future<void> _copyIp() async {
    final ip = _ip;
    if (ip == null || ip.isEmpty) return;
    final text = '$ip:${ServerConfig.port}';
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Copied $text')));
  }

  Future<void> _refresh() async {
    setState(() => _busy = true);
    await LocalServerService.instance.refreshLanAddresses();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _test() async {
    setState(() {
      _busy = true;
      _probeHint = null;
    });
    final result = await CounterHttpProbe.test(
      port: ServerConfig.port,
      lanIp: _ip,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _probeHint = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final status = NetworkSyncStatus.instance;
    final online = status.serverRunning;
    final ip = _ip;
    final theme = Theme.of(context);
    final bindError = status.serverBindError;
    final noLan = online && (ip == null || ip.isEmpty);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.circle,
                size: 14,
                color: online ? Colors.green : theme.colorScheme.error,
              ),
              title: const Text('LabKOT Counter'),
              subtitle: Text(online ? 'Status: Online' : 'Status: Offline'),
            ),
            Text(
              'Staff Connection',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text('IP Address: ${ip ?? 'Not detected'}'),
            Text('Port: ${ServerConfig.port}'),
            const SizedBox(height: 8),
            Text(
              'Waiter & Kitchen devices must be connected to the same network.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: ip == null || _busy ? null : _copyIp,
                  icon: const Icon(Icons.copy),
                  label: const Text('Copy IP'),
                ),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _refresh,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Refresh Network'),
                ),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _test,
                  icon: const Icon(Icons.network_check),
                  label: const Text('Test Connection'),
                ),
              ],
            ),
            if (bindError != null) ...[
              const SizedBox(height: 12),
              Text(
                bindError,
                style: TextStyle(color: theme.colorScheme.error, fontSize: 13),
              ),
            ],
            if (noLan) ...[
              const SizedBox(height: 12),
              Text(
                'This PC has no restaurant LAN IP yet. Connect Ethernet or Wi‑Fi. '
                'Counter can still run locally; Waiter/Kitchen need the same network.',
                style: TextStyle(color: theme.colorScheme.error, fontSize: 13),
              ),
            ],
            if (_probeHint != null) ...[
              const SizedBox(height: 8),
              Text(_probeHint!, style: theme.textTheme.bodySmall),
            ],
            const Divider(height: 28),
            Text(
              'Health',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            _HealthRow(
              label: 'SQLite database',
              ok: DatabaseService.instance.isOpen || status.databaseOpen,
            ),
            _HealthRow(
              label: 'HTTP server :${ServerConfig.port}',
              ok: LocalServerService.instance.isRunning,
            ),
            _HealthRow(
              label: 'WebSocket hub',
              ok: LocalServerService.instance.isRunning,
              detail: '${WebSocketService.instance.clientCount} client(s)',
            ),
            _HealthRow(
              label: 'LAN address',
              ok: ip != null && ip.isNotEmpty,
              detail: ip,
            ),
            _HealthRow(
              label: 'UDP discovery :${LanBeacon.port}',
              ok: status.udpBeaconAvailable || LanBeacon.instance.isRunning,
              detail:
                  (status.udpBeaconAvailable || LanBeacon.instance.isRunning)
                  ? null
                  : 'Unavailable — use manual IP on Waiter/Kitchen',
            ),
          ],
        ),
      ),
    );
  }
}

class _HealthRow extends StatelessWidget {
  const _HealthRow({required this.label, required this.ok, this.detail});

  final String label;
  final bool ok;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            ok ? Icons.check_circle : Icons.warning_amber,
            size: 18,
            color: ok ? Colors.green : Colors.orange.shade800,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              detail == null || detail!.isEmpty ? label : '$label — $detail',
            ),
          ),
        ],
      ),
    );
  }
}
