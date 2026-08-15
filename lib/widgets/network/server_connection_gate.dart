import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../providers/order_provider.dart';
import '../../services/network/connection_error_text.dart';
import '../../services/network/lan_counter_discovery.dart';
import '../../services/network/lan_endpoint_store.dart';
import '../../services/network/network_sync_status.dart';
import '../../services/network/server_config.dart';
import '../../services/order_service.dart';

/// Shows a Counter connection screen until the billing master is reachable.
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
        return _CounterConnectionView(
          status: NetworkSyncStatus.instance,
        );
      },
    );
  }

  bool _shouldShowContent(OrderService orderService) {
    final status = NetworkSyncStatus.instance;
    if (status.role != NetworkRole.client) return true;

    if (!ServerConfig.isClientEndpointReady) return false;

    // Once floor data is loaded, keep UI visible during brief WS reconnects.
    if (orderService.tables.isNotEmpty) return true;

    if (status.waitingForServer) return false;

    return status.connectionHealth != ConnectionHealth.disconnected;
  }
}

class _CounterConnectionView extends StatefulWidget {
  const _CounterConnectionView({required this.status});

  final NetworkSyncStatus status;

  @override
  State<_CounterConnectionView> createState() => _CounterConnectionViewState();
}

class _CounterConnectionViewState extends State<_CounterConnectionView> {
  late final TextEditingController _hostController;
  late final TextEditingController _portController;
  String? _formError;
  bool _connecting = false;

  @override
  void initState() {
    super.initState();
    final host = widget.status.serverHost.trim();
    _hostController = TextEditingController(
      text: _isLoopback(host) ? '' : host,
    );
    _portController = TextEditingController(
      text: '${widget.status.serverPort}',
    );
    LanCounterDiscovery.instance.addListener(_onDiscovery);
    unawaited(LanCounterDiscovery.instance.start());
  }

  @override
  void dispose() {
    LanCounterDiscovery.instance.removeListener(_onDiscovery);
    unawaited(LanCounterDiscovery.instance.stop());
    _hostController.dispose();
    _portController.dispose();
    super.dispose();
  }

  void _onDiscovery() {
    if (mounted) setState(() {});
  }

  bool _isLoopback(String host) {
    final h = host.trim().toLowerCase();
    return h == '127.0.0.1' || h == 'localhost' || h == '::1';
  }

  Future<void> _applyHost(String host, {int? port}) async {
    final trimmed = host.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _formError =
            'Enter the Counter IP from LabKOT Counter → Settings, or tap Find Counter.';
      });
      return;
    }
    if (!kDebugMode && _isLoopback(trimmed)) {
      setState(() {
        _formError =
            'Use the Counter Wi‑Fi IP from LabKOT Counter → Settings. Do not use 127.0.0.1.';
      });
      return;
    }
    final parsedPort =
        port ?? int.tryParse(_portController.text.trim()) ?? ServerConfig.port;
    if (parsedPort < 1 || parsedPort > 65535) {
      setState(() => _formError = 'Port must be between 1 and 65535.');
      return;
    }

    setState(() {
      _formError = null;
      _connecting = true;
      _hostController.text = trimmed;
      _portController.text = '$parsedPort';
    });

    ServerConfig.applyClientEndpoint(host: trimmed, port: parsedPort);
    if (!ServerConfig.isClientEndpointReady) {
      setState(() {
        _connecting = false;
        _formError =
            'That address is not a restaurant Counter. Copy the Wi‑Fi IP from LabKOT Counter → Settings.';
      });
      return;
    }

    NetworkSyncStatus.instance.configure(
      role: NetworkRole.client,
      host: ServerConfig.host,
      port: ServerConfig.port,
    );
    await LanEndpointStore.instance.save();
    if (!mounted) return;
    await OrderProvider.of(context).retargetClientEndpoint();
    if (mounted) setState(() => _connecting = false);
  }

  Future<void> _applyTypedEndpoint() => _applyHost(_hostController.text);

  Future<void> _useDifferentCounter() async {
    await LanEndpointStore.instance.clear();
    _hostController.clear();
    _portController.text = '${ServerConfig.defaultPort}';
    setState(() => _formError = null);
    if (!mounted) return;
    await OrderProvider.of(context).retargetClientEndpoint();
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.status;
    final theme = Theme.of(context);
    final endpointReady = ServerConfig.isClientEndpointReady;
    final targetHost = ServerConfig.host.trim();
    final targetLabel = targetHost.isEmpty
        ? 'Counter'
        : '$targetHost:${ServerConfig.port}';
    final errorText = _formError ??
        (status.httpStatus == HttpConnectionStatus.error ||
                (status.lastError != null && endpointReady)
            ? friendlyCounterConnectionError(
                raw: status.lastError,
                host: targetHost,
                port: ServerConfig.port,
              )
            : null);
    final discovered = LanCounterDiscovery.instance.counters;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.wifi_tethering,
                    size: 48,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Connect to Counter',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Start LabKOT Counter on the billing computer, join the same restaurant Wi‑Fi, then find the Counter or type the IP from Counter → Settings.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  if (endpointReady) ...[
                    const SizedBox(height: 24),
                    const Center(child: CircularProgressIndicator()),
                    const SizedBox(height: 16),
                    Text(
                      'Connecting to $targetLabel',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    if (status.connectionAttemptCount > 0) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Attempt ${status.connectionAttemptCount}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: _connecting ? null : _useDifferentCounter,
                      child: const Text('Use a different Counter'),
                    ),
                  ],
                  const SizedBox(height: 20),
                  OutlinedButton.icon(
                    onPressed: () => LanCounterDiscovery.instance.start(),
                    icon: LanCounterDiscovery.instance.isScanning
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.search),
                    label: Text(
                      LanCounterDiscovery.instance.isScanning
                          ? 'Searching this Wi‑Fi…'
                          : 'Find Counter',
                    ),
                  ),
                  if (discovered.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Found on this network',
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    for (final counter in discovered)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.point_of_sale),
                        title: Text(counter.label),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _connecting
                            ? null
                            : () => _applyHost(
                                  counter.host,
                                  port: counter.port,
                                ),
                      ),
                  ],
                  const SizedBox(height: 16),
                  TextField(
                    controller: _hostController,
                    enabled: !_connecting,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'Counter IP',
                      hintText: '192.168.1.23',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _applyTypedEndpoint(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _portController,
                    enabled: !_connecting,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Port',
                      hintText: '8765',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _applyTypedEndpoint(),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _connecting ? null : _applyTypedEndpoint,
                    child: Text(_connecting ? 'Connecting…' : 'Connect'),
                  ),
                  if (errorText != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      errorText,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
