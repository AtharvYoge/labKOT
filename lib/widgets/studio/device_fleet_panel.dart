import 'package:flutter/material.dart';

import '../../models/hardware/fleet_device.dart';
import '../../services/hardware/device_fleet_service.dart';
import '../../studio/studio_section.dart';

/// Unified Studio overview of printers + QuiKOT devices.
///
/// Inventory is config-backed; live ops delegate to existing management
/// services. Deep editing stays on Printers / QuiKOT sections.
class DeviceFleetPanel extends StatefulWidget {
  const DeviceFleetPanel({
    super.key,
    this.onOpenSection,
  });

  /// Optional navigation to detail Studio sections.
  final ValueChanged<StudioSection>? onOpenSection;

  @override
  State<DeviceFleetPanel> createState() => _DeviceFleetPanelState();
}

class _DeviceFleetPanelState extends State<DeviceFleetPanel> {
  final _fleet = DeviceFleetService.instance;
  String? _busyId;
  String? _message;

  @override
  void initState() {
    super.initState();
    _fleet.addListener(_onChanged);
  }

  @override
  void dispose() {
    _fleet.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _run(
    FleetDeviceRef ref,
    Future<void> Function() action, {
    String? okMessage,
  }) async {
    setState(() {
      _busyId = ref.id;
      _message = null;
    });
    try {
      await action();
      if (okMessage != null && mounted) {
        setState(() => _message = okMessage);
      }
    } catch (e) {
      if (mounted) setState(() => _message = e.toString());
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = _fleet.summary;
    final rows = _fleet.inventory;
    final colorScheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Device Fleet',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 8),
        Text(
          'Central view of remembered printers and QuiKOT devices. '
          'Inventory is saved with Studio; live status is session-local on '
          'this master.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _SummaryChip(
              label: 'Total',
              value: '${summary.total}',
              color: colorScheme.primary,
            ),
            _SummaryChip(
              label: 'Printers',
              value: '${summary.printerCount}',
              color: Colors.indigo,
            ),
            _SummaryChip(
              label: 'QuiKOT',
              value: '${summary.quikotCount}',
              color: Colors.teal,
            ),
            _SummaryChip(
              label: 'Online',
              value: '${summary.online}',
              color: Colors.green.shade700,
            ),
            _SummaryChip(
              label: 'Offline',
              value: '${summary.offline}',
              color: Colors.orange.shade800,
            ),
            if (summary.error > 0)
              _SummaryChip(
                label: 'Error',
                value: '${summary.error}',
                color: colorScheme.error,
              ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            FilledButton.icon(
              onPressed: _fleet.isDiscovering
                  ? null
                  : () async {
                      setState(() => _message = null);
                      await _fleet.discoverAll();
                      if (mounted) {
                        setState(() => _message = 'Discovery finished');
                      }
                    },
              icon: _fleet.isDiscovering
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.radar),
              label: const Text('Discover all'),
            ),
            const SizedBox(width: 12),
            OutlinedButton(
              onPressed: widget.onOpenSection == null
                  ? null
                  : () => widget.onOpenSection!(StudioSection.printers),
              child: const Text('Printers'),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: widget.onOpenSection == null
                  ? null
                  : () => widget.onOpenSection!(StudioSection.quikot),
              child: const Text('QuiKOT'),
            ),
          ],
        ),
        if (_message != null) ...[
          const SizedBox(height: 12),
          Text(_message!),
        ],
        const SizedBox(height: 16),
        if (rows.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'No devices remembered yet. Use Discover, then remember '
                'devices under Printers or QuiKOT and Save.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
              ),
            ),
          )
        else
          for (final row in rows)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Icon(
                  row.isPrinter
                      ? Icons.print_outlined
                      : Icons.developer_board_outlined,
                  color: _statusColor(row.status, colorScheme),
                ),
                title: Text(row.displayName),
                subtitle: Text(
                  [
                    row.ref.kind.label,
                    row.transportLabel,
                    row.roleLabel,
                    row.status.label,
                    if (row.isDefaultReceipt) 'Default receipt',
                    if (row.isDefaultKitchen) 'Default kitchen',
                    if (row.paired == true) 'Paired',
                    if (row.paired == false && row.isQuikot) 'Unpaired',
                    if (row.detail != null) row.detail!,
                  ].join(' · '),
                ),
                isThreeLine: true,
                trailing: _busyId == row.ref.id
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : PopupMenuButton<String>(
                        onSelected: (action) async {
                          switch (action) {
                            case 'connect':
                              await _run(
                                row.ref,
                                () => _fleet.connect(row.ref),
                                okMessage: 'Connected ${row.displayName}',
                              );
                            case 'disconnect':
                              await _run(
                                row.ref,
                                () => _fleet.disconnect(row.ref),
                                okMessage: 'Disconnected ${row.displayName}',
                              );
                            case 'test':
                              await _run(row.ref, () async {
                                final result = await _fleet.testPrint(row.ref);
                                if (result == null || !result.accepted) {
                                  throw StateError('Test print failed');
                                }
                              }, okMessage: 'Test print sent');
                            case 'health':
                              await _run(row.ref, () async {
                                final report =
                                    await _fleet.verifyHealth(row.ref);
                                if (report == null || !report.isHealthy) {
                                  throw StateError(
                                    report?.message ?? 'Health check failed',
                                  );
                                }
                              }, okMessage: 'Health OK');
                            case 'printers':
                              widget.onOpenSection
                                  ?.call(StudioSection.printers);
                            case 'quikot':
                              widget.onOpenSection?.call(StudioSection.quikot);
                          }
                        },
                        itemBuilder: (context) => [
                          const PopupMenuItem(
                            value: 'connect',
                            child: Text('Connect'),
                          ),
                          const PopupMenuItem(
                            value: 'disconnect',
                            child: Text('Disconnect'),
                          ),
                          if (row.isPrinter)
                            const PopupMenuItem(
                              value: 'test',
                              child: Text('Test print'),
                            ),
                          if (row.isQuikot)
                            const PopupMenuItem(
                              value: 'health',
                              child: Text('Verify health'),
                            ),
                          PopupMenuItem(
                            value: row.isPrinter ? 'printers' : 'quikot',
                            child: Text(
                              row.isPrinter
                                  ? 'Open Printers'
                                  : 'Open QuiKOT',
                            ),
                          ),
                        ],
                      ),
              ),
            ),
      ],
    );
  }

  Color _statusColor(FleetLiveStatus status, ColorScheme scheme) {
    return switch (status) {
      FleetLiveStatus.online => Colors.green.shade700,
      FleetLiveStatus.busy => Colors.blue.shade700,
      FleetLiveStatus.offline => Colors.orange.shade800,
      FleetLiveStatus.error => scheme.error,
      FleetLiveStatus.unknown => scheme.onSurfaceVariant,
    };
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
          ),
        ],
      ),
    );
  }
}
