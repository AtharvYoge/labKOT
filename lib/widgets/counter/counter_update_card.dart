import 'dart:async';

import 'package:flutter/material.dart';

import '../../release/app_release_info.dart';
import '../../services/updates/counter_update_service.dart';
import '../branding/labkot_loading.dart';

/// Software update card for Counter Settings (Windows only).
///
/// One simple action: when a newer release is published, staff see
/// "Update available" and a single Install button. Data is preserved —
/// the installer replaces application binaries only.
class CounterUpdateCard extends StatelessWidget {
  const CounterUpdateCard({super.key});

  Future<void> _confirmInstall(BuildContext context) async {
    final service = CounterUpdateService.instance;
    final version = service.manifest?.version;
    if (version == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Install update?'),
        content: Text(
          'LabKOT Counter will close, update to version $version, and reopen '
          'automatically in about a minute.\n\n'
          'Orders, menu, sales history, and settings are preserved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Install and restart'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      unawaited(service.downloadAndInstall());
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = CounterUpdateService.instance;
    if (!service.isSupported) return const SizedBox.shrink();

    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final theme = Theme.of(context);
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    service.updateAvailable
                        ? Icons.system_update_alt
                        : Icons.security_update_good_outlined,
                    color: service.updateAvailable
                        ? theme.colorScheme.primary
                        : null,
                  ),
                  title: const Text('Software update'),
                  subtitle: Text(
                    'Version ${AppReleaseInfo.displayVersion} installed',
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: _body(context, service),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _body(BuildContext context, CounterUpdateService service) {
    final theme = Theme.of(context);
    switch (service.phase) {
      case CounterUpdatePhase.checking:
        return const Row(
          children: [
            LabkotLoading.inline(),
            SizedBox(width: 10),
            Text('Checking for updates…'),
          ],
        );

      case CounterUpdatePhase.updateAvailable:
        final version = service.manifest?.version ?? '';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Version $version is available.',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              'Counter restarts once to finish. Orders, menu, and settings '
              'are kept.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: () => _confirmInstall(context),
                icon: const Icon(Icons.system_update_alt),
                label: const Text('Install update'),
              ),
            ),
          ],
        );

      case CounterUpdatePhase.downloading:
        final percent = (service.downloadProgress * 100).round();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LinearProgressIndicator(value: service.downloadProgress),
            const SizedBox(height: 8),
            Text('Downloading update… $percent%'),
          ],
        );

      case CounterUpdatePhase.restarting:
        return const Row(
          children: [
            LabkotLoading.inline(),
            SizedBox(width: 10),
            Expanded(child: Text('Restarting to finish the update…')),
          ],
        );

      case CounterUpdatePhase.failed:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              service.errorText ?? 'Update failed. Try again later.',
              style: TextStyle(color: theme.colorScheme.error, fontSize: 13),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => unawaited(service.checkForUpdates(manual: true)),
              child: const Text('Try again'),
            ),
          ],
        );

      case CounterUpdatePhase.upToDate:
      case CounterUpdatePhase.idle:
        return Row(
          children: [
            Expanded(
              child: Text(
                service.phase == CounterUpdatePhase.upToDate
                    ? 'Counter is up to date.'
                    : 'Updates install with one tap — no USB drive or '
                          'technician needed.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            TextButton(
              onPressed: () => unawaited(service.checkForUpdates(manual: true)),
              child: const Text('Check for updates'),
            ),
          ],
        );
    }
  }
}
