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
import '../branding/labkot_loading.dart';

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
        return _CounterConnectionView(status: NetworkSyncStatus.instance);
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
  bool _manualAddressOpen = false;

  bool get _developerUi => kDebugMode;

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
            'Find Counter on this Wi‑Fi, or enter the Counter address.';
      });
      return;
    }
    if (!kDebugMode && _isLoopback(trimmed)) {
      setState(() {
        _formError =
            'Connect to the restaurant Counter on Wi‑Fi, not this device.';
      });
      return;
    }
    final parsedPort =
        port ??
        (_developerUi
            ? int.tryParse(_portController.text.trim()) ?? ServerConfig.port
            : ServerConfig.defaultPort);
    if (parsedPort < 1 || parsedPort > 65535) {
      setState(() => _formError = 'Could not connect to Counter. Try again.');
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
            'That is not a restaurant Counter. Find Counter on this Wi‑Fi.';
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
    setState(() {
      _formError = null;
      _manualAddressOpen = false;
    });
    if (!mounted) return;
    await OrderProvider.of(context).retargetClientEndpoint();
  }

  String? _errorText({required bool endpointReady}) {
    if (_formError != null) return _formError;
    final status = widget.status;
    if (status.httpStatus != HttpConnectionStatus.error) return null;
    if (!endpointReady && status.lastError == null) return null;
    return friendlyCounterConnectionError(
      raw: status.lastError,
      host: ServerConfig.host,
      port: ServerConfig.port,
    );
  }

  String _discoveredTitle(DiscoveredCounter counter, int index, int total) {
    if (_developerUi) return counter.label;
    if (total == 1) return 'LabKOT Counter';
    return 'Counter ${index + 1}';
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.status;
    final theme = Theme.of(context);
    final endpointReady = ServerConfig.isClientEndpointReady;
    final errorText = _errorText(endpointReady: endpointReady);
    final discovered = LanCounterDiscovery.instance.counters;
    final scanning = LanCounterDiscovery.instance.isScanning;

    if (endpointReady && !_developerUi) {
      return _ConnectingScreen(
        errorText: errorText,
        connecting: _connecting,
        onUseDifferent: _useDifferentCounter,
      );
    }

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
                  const LabkotMark(),
                  const SizedBox(height: 28),
                  Text(
                    'Connect to Counter',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Start LabKOT Counter on the billing computer, join the same restaurant Wi‑Fi, then find Counter.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                  if (endpointReady) ...[
                    const SizedBox(height: 28),
                    const Center(child: LabkotLoading.compact()),
                    const SizedBox(height: 16),
                    Text(
                      _developerUi
                          ? 'Connecting to ${ServerConfig.host}:${ServerConfig.port}'
                          : 'Connecting to Counter',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    if (_developerUi && status.connectionAttemptCount > 0) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Attempt ${status.connectionAttemptCount}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ],
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _connecting ? null : _useDifferentCounter,
                      child: const Text('Use a different Counter'),
                    ),
                  ],
                  const SizedBox(height: 20),
                  OutlinedButton.icon(
                    onPressed: () => LanCounterDiscovery.instance.start(),
                    icon: scanning
                        ? const LabkotLoading.inline()
                        : const Icon(Icons.search),
                    label: Text(
                      scanning ? 'Searching this Wi‑Fi…' : 'Find Counter',
                    ),
                  ),
                  if (discovered.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Found on this Wi‑Fi',
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(height: 4),
                    for (var i = 0; i < discovered.length; i++)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.point_of_sale_outlined,
                          color: theme.colorScheme.primary,
                        ),
                        title: Text(
                          _discoveredTitle(discovered[i], i, discovered.length),
                        ),
                        subtitle: _developerUi
                            ? Text(discovered[i].label)
                            : const Text('On this restaurant network'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _connecting
                            ? null
                            : () => _applyHost(
                                discovered[i].host,
                                port: discovered[i].port,
                              ),
                      ),
                  ],
                  const SizedBox(height: 8),
                  if (_developerUi)
                    _DeveloperAddressFields(
                      hostController: _hostController,
                      portController: _portController,
                      connecting: _connecting,
                      onSubmit: _applyTypedEndpoint,
                    )
                  else
                    _ProductionAddressFields(
                      hostController: _hostController,
                      expanded: _manualAddressOpen,
                      connecting: _connecting,
                      onToggle: () {
                        setState(
                          () => _manualAddressOpen = !_manualAddressOpen,
                        );
                      },
                      onSubmit: _applyTypedEndpoint,
                    ),
                  if (_developerUi || _manualAddressOpen) ...[
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _connecting ? null : _applyTypedEndpoint,
                      child: _connecting
                          ? const LabkotLoading.inline()
                          : const Text('Connect'),
                    ),
                  ],
                  if (errorText != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      errorText,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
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

class _ConnectingScreen extends StatelessWidget {
  const _ConnectingScreen({
    required this.errorText,
    required this.connecting,
    required this.onUseDifferent,
  });

  final String? errorText;
  final bool connecting;
  final VoidCallback onUseDifferent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            children: [
              const Expanded(
                child: Center(
                  child: LabkotLoading.compact(
                    caption: 'Connecting to Counter',
                  ),
                ),
              ),
              if (errorText != null) ...[
                Text(
                  errorText!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: theme.colorScheme.error,
                  ),
                ),
                const SizedBox(height: 16),
              ],
              TextButton(
                onPressed: connecting ? null : onUseDifferent,
                child: const Text('Use a different Counter'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductionAddressFields extends StatelessWidget {
  const _ProductionAddressFields({
    required this.hostController,
    required this.expanded,
    required this.connecting,
    required this.onToggle,
    required this.onSubmit,
  });

  final TextEditingController hostController;
  final bool expanded;
  final bool connecting;
  final VoidCallback onToggle;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextButton(
          onPressed: connecting ? null : onToggle,
          child: Text(expanded ? 'Hide address' : 'Enter address'),
        ),
        if (expanded) ...[
          TextField(
            controller: hostController,
            enabled: !connecting,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Counter address',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (_) => onSubmit(),
          ),
        ],
      ],
    );
  }
}

class _DeveloperAddressFields extends StatelessWidget {
  const _DeveloperAddressFields({
    required this.hostController,
    required this.portController,
    required this.connecting,
    required this.onSubmit,
  });

  final TextEditingController hostController;
  final TextEditingController portController;
  final bool connecting;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextField(
          controller: hostController,
          enabled: !connecting,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            labelText: 'Counter IP',
            hintText: '192.168.1.23',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (_) => onSubmit(),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: portController,
          enabled: !connecting,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            labelText: 'Port',
            hintText: '8765',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (_) => onSubmit(),
        ),
      ],
    );
  }
}
