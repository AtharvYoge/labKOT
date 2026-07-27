import 'package:flutter/material.dart';

import 'dashboard_panel.dart';

/// High-level Counter health only — no IPs, ports, or protocol details.
class SystemHealthStrip extends StatelessWidget {
  const SystemHealthStrip({
    super.key,
    required this.systemOnline,
    required this.connectedDevices,
  });

  final bool systemOnline;
  final int connectedDevices;

  @override
  Widget build(BuildContext context) {
    return DashboardPanel(
      title: 'System',
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        children: [
          _HealthChip(
            label: systemOnline ? 'System Online' : 'System Offline',
            ok: systemOnline,
          ),
          _HealthChip(
            label: connectedDevices == 0
                ? 'No devices connected'
                : '$connectedDevices device${connectedDevices == 1 ? '' : 's'} connected',
            ok: connectedDevices > 0,
            neutral: connectedDevices == 0 && systemOnline,
          ),
        ],
      ),
    );
  }
}

class _HealthChip extends StatelessWidget {
  const _HealthChip({
    required this.label,
    required this.ok,
    this.neutral = false,
  });

  final String label;
  final bool ok;
  final bool neutral;

  @override
  Widget build(BuildContext context) {
    final color = neutral
        ? Theme.of(context).colorScheme.onSurfaceVariant
        : ok
            ? Colors.green.shade700
            : Colors.orange.shade800;
    final bg = neutral
        ? Theme.of(context).colorScheme.surfaceContainerHighest
        : ok
            ? Colors.green.withValues(alpha: 0.12)
            : Colors.orange.withValues(alpha: 0.12);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}
