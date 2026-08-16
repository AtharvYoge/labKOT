import 'package:flutter/material.dart';

import '../../models/configuration/configuration_sections.dart';
import '../../models/hardware/quikot_device_types.dart';
import '../../models/hardware/quikot_onboarding.dart';
import '../../services/hardware/quikot_device_management_service.dart';

/// Studio QuiKOT — discover, onboard (pair), role, rename, health check.
///
/// Edits [QuikotDevicePreferences] draft; Studio Save persists. Live pairing /
/// health use [QuikotDeviceManagementService] session adapters.
class QuikotPanel extends StatefulWidget {
  const QuikotPanel({
    super.key,
    required this.value,
    required this.onChanged,
    this.kitchenStations = const [],
  });

  final QuikotDevicePreferences value;
  final ValueChanged<QuikotDevicePreferences> onChanged;

  /// Catalog from [WorkflowConfiguration.kitchenStations] for assignment.
  final List<KitchenStation> kitchenStations;

  @override
  State<QuikotPanel> createState() => _QuikotPanelState();
}

class _QuikotPanelState extends State<QuikotPanel> {
  final QuikotDeviceManagementService _management =
      QuikotDeviceManagementService.instance;
  final Map<String, QuikotHealthReport?> _healthById = {};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _management.addListener(_onManagementChanged);
  }

  @override
  void dispose() {
    _management.removeListener(_onManagementChanged);
    super.dispose();
  }

  void _onManagementChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _discover() async {
    setState(() => _busy = true);
    try {
      await _management.discover();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _onboard(
    DiscoveredQuikotDevice device, {
    QuikotDeviceRole? role,
  }) async {
    setState(() => _busy = true);
    try {
      final result = await _management.onboardDiscoveredDevice(
        discovered: device,
        role: role ?? device.suggestedRole,
        persist: false,
      );
      widget.onChanged(widget.value.remember(result.device));
      _healthById[result.device.id] = result.health;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.message ?? (result.succeeded ? 'Onboarded' : 'Failed'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _remove(String id) {
    widget.onChanged(widget.value.remove(id));
    _healthById.remove(id);
  }

  void _setRole(SavedQuikotDevice device, QuikotDeviceRole role) {
    widget.onChanged(widget.value.assignRole(device.id, role));
  }

  Future<void> _assignStation(SavedQuikotDevice device) async {
    final stations = widget.kitchenStations;
    if (stations.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Add kitchen stations in Workflow Builder, then assign here.',
          ),
        ),
      );
      return;
    }
    final next = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Assign kitchen station'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, ''),
            child: const Text('Clear assignment'),
          ),
          for (final station in stations)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, station.id),
              child: Text(
                '${station.label} (${station.id})'
                '${device.stationId == station.id ? ' · current' : ''}',
              ),
            ),
        ],
      ),
    );
    if (next == null) return;
    final trimmed = next.trim();
    widget.onChanged(
      widget.value.updateBindings(
        device.id,
        stationId: trimmed.isEmpty ? null : trimmed,
        clearStationId: trimmed.isEmpty,
      ),
    );
  }

  String? _stationLabel(String? stationId) {
    final key = stationId?.trim();
    if (key == null || key.isEmpty) return null;
    for (final station in widget.kitchenStations) {
      if (station.id == key) return station.label;
    }
    return key;
  }

  Future<void> _rename(SavedQuikotDevice device) async {
    final controller = TextEditingController(text: device.displayName);
    final next = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rename QuiKOT device'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Display name'),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (next == null) return;
    widget.onChanged(widget.value.rename(device.id, next));
  }

  Future<void> _pair(SavedQuikotDevice device) async {
    setState(() => _busy = true);
    try {
      final paired = await _management.pairDevice(
        device: device,
        persist: false,
      );
      widget.onChanged(widget.value.remember(paired));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Paired · token ${paired.pairingToken}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Pair failed: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _health(SavedQuikotDevice device) async {
    setState(() => _busy = true);
    try {
      _management.ensureAdapterFor(device);
      if (device.pairingToken != null) {
        await _management.pairDevice(device: device, persist: false);
      }
      final report = await _management.verifyHealth(device.id);
      setState(() => _healthById[device.id] = report);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            report.isHealthy
                ? 'Health OK · ${report.ackId ?? 'acked'}'
                : (report.message ?? 'Unhealthy'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = widget.value;
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'QuiKOT devices',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: _busy ? null : _discover,
              icon: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.radar),
              label: Text(_management.isDiscovering ? 'Scanning…' : 'Discover'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Discover devices, then Onboard (pair + health) or configure role / '
          'name on saved devices. Studio Save persists the draft.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Saved',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        if (prefs.devices.isEmpty)
          const _EmptyHint(
            message: 'No saved QuiKOT devices. Discover below and tap Onboard.',
          )
        else
          for (final device in prefs.devices)
            _SavedQuikotTile(
              device: device,
              status: _management.statusOf(device.id),
              pairing: _management.pairingStateOf(device.id),
              health: _healthById[device.id],
              stationLabel: _stationLabel(device.stationId),
              onRoleChanged: (role) => _setRole(device, role),
              onAssignStation: () => _assignStation(device),
              onRename: () => _rename(device),
              onPair: () => _pair(device),
              onHealth: () => _health(device),
              onRemove: () => _remove(device.id),
            ),
        const SizedBox(height: 24),
        Text(
          'Discovered',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        if (_management.discovered.isEmpty)
          const _EmptyHint(message: 'Tap Discover to scan for QuiKOT devices.')
        else
          for (final device in _management.discovered)
            _DiscoveredQuikotTile(
              device: device,
              alreadySaved: prefs.deviceById(device.id) != null,
              onOnboard: _busy ? null : () => _onboard(device),
              onOnboardAsWaiter: _busy
                  ? null
                  : () => _onboard(device, role: QuikotDeviceRole.waiterCall),
              onOnboardAsKitchen: _busy
                  ? null
                  : () => _onboard(device, role: QuikotDeviceRole.kitchenBump),
            ),
      ],
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _SavedQuikotTile extends StatelessWidget {
  const _SavedQuikotTile({
    required this.device,
    required this.status,
    required this.pairing,
    required this.health,
    required this.stationLabel,
    required this.onRoleChanged,
    required this.onAssignStation,
    required this.onRename,
    required this.onPair,
    required this.onHealth,
    required this.onRemove,
  });

  final SavedQuikotDevice device;
  final QuikotDeviceStatus status;
  final QuikotPairingState? pairing;
  final QuikotHealthReport? health;
  final String? stationLabel;
  final ValueChanged<QuikotDeviceRole> onRoleChanged;
  final VoidCallback onAssignStation;
  final VoidCallback onRename;
  final VoidCallback onPair;
  final VoidCallback onHealth;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final healthLabel = health == null
        ? null
        : (health!.isHealthy ? 'Healthy' : 'Unhealthy');
    final station = stationLabel?.trim();
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.developer_board_outlined,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        device.displayName,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${device.transport.label} · ${status.label}'
                        ' · ${pairing?.label ?? 'Unpaired'}'
                        '${device.pairingToken != null ? ' · token' : ''}'
                        '${station != null && station.isNotEmpty ? ' · $station' : ''}'
                        '${healthLabel != null ? ' · $healthLabel' : ''}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Assign station',
                  onPressed: onAssignStation,
                  icon: const Icon(Icons.place_outlined),
                ),
                IconButton(
                  tooltip: 'Rename',
                  onPressed: onRename,
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: 'Pair',
                  onPressed: onPair,
                  icon: const Icon(Icons.link),
                ),
                IconButton(
                  tooltip: 'Health check',
                  onPressed: onHealth,
                  icon: const Icon(Icons.monitor_heart_outlined),
                ),
                IconButton(
                  tooltip: 'Remove',
                  onPressed: onRemove,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final role in QuikotDeviceRole.values)
                  ChoiceChip(
                    label: Text(role.label),
                    selected: device.role == role,
                    onSelected: (_) => onRoleChanged(role),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DiscoveredQuikotTile extends StatelessWidget {
  const _DiscoveredQuikotTile({
    required this.device,
    required this.alreadySaved,
    required this.onOnboard,
    required this.onOnboardAsWaiter,
    required this.onOnboardAsKitchen,
  });

  final DiscoveredQuikotDevice device;
  final bool alreadySaved;
  final VoidCallback? onOnboard;
  final VoidCallback? onOnboardAsWaiter;
  final VoidCallback? onOnboardAsKitchen;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(
          Icons.sensors,
          color: device.status == QuikotDeviceStatus.online
              ? colorScheme.primary
              : colorScheme.outline,
        ),
        title: Text(device.displayName),
        subtitle: Text(
          '${device.transport.label} · ${device.status.label}'
          '${device.suggestedRole != null ? ' · ${device.suggestedRole!.label}' : ''}'
          ' · ${device.firmwareLabel}',
        ),
        trailing: alreadySaved
            ? const Text('Saved')
            : Wrap(
                spacing: 4,
                children: [
                  TextButton(
                    onPressed: onOnboard,
                    child: const Text('Onboard'),
                  ),
                  IconButton(
                    tooltip: 'Onboard as waiter call',
                    onPressed: onOnboardAsWaiter,
                    icon: const Icon(Icons.room_service_outlined),
                  ),
                  IconButton(
                    tooltip: 'Onboard as kitchen bump',
                    onPressed: onOnboardAsKitchen,
                    icon: const Icon(Icons.soup_kitchen_outlined),
                  ),
                ],
              ),
      ),
    );
  }
}
