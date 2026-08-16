import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../release/app_release_info.dart';
import '../../services/auth/auth_session_service.dart';
import '../../services/auth/staff_auth_service.dart';
import '../../services/configuration/configuration_service.dart';
import '../../models/auth/staff_role.dart';
import '../../services/network/network_sync_status.dart';
import '../../services/release/diagnostics_service.dart';
import '../../services/release/license_service.dart';
import '../../widgets/counter/counter_network_card.dart';
import '../../widgets/counter/counter_update_card.dart';

/// Counter settings — ops info + commercial About / diagnostics.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String? _diagHint;

  Future<void> _copyDiagnostics() async {
    final snap = await DiagnosticsService().collect();
    await Clipboard.setData(ClipboardData(text: snap.toPrettyJson()));
    if (!mounted) return;
    setState(() => _diagHint = 'Diagnostics copied');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        NetworkSyncStatus.instance,
        AuthSessionService.instance,
        ConfigurationService.instance,
        LicenseService.instance,
      ]),
      builder: (context, _) {
        final auth = AuthSessionService.instance;
        final staffAuthOn = ConfigurationService.instance.features.isEnabled(
          'staffAuth',
        );
        final license = LicenseService.instance.entitlement;

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'LabKOT Counter',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Billing master terminal — SQLite + LAN server',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            if (staffAuthOn)
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.badge_outlined),
                      title: const Text('Signed in'),
                      subtitle: Text(
                        auth.isSignedIn
                            ? '${auth.displayName} · ${auth.role?.label}'
                            : 'Not signed in',
                      ),
                    ),
                    if (auth.isSignedIn) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.logout),
                        title: const Text('Sign out'),
                        onTap: () async {
                          await StaffAuthService.instance.logout();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            if (staffAuthOn) const SizedBox(height: 12),
            const CounterNetworkCard(),
            const SizedBox(height: 12),
            const CounterUpdateCard(),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: Text(AppReleaseInfo.productName),
                    subtitle: Text(
                      '${AppReleaseInfo.displayVersion} · '
                      '${AppReleaseInfo.channelLabel}',
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.devices_other_outlined),
                    title: const Text('Platform'),
                    subtitle: Text(kIsWeb ? 'Web' : defaultTargetPlatform.name),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.verified_outlined),
                    title: const Text('License'),
                    subtitle: Text(
                      LicenseService.instance.licensingEnabled
                          ? license.status.name
                          : 'Open mode (commercialLicensing off)',
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.bug_report_outlined),
                    title: const Text('Copy diagnostics'),
                    subtitle: Text(_diagHint ?? 'Support bundle JSON'),
                    onTap: () => unawaited(_copyDiagnostics()),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Waiter and kitchen tablets must be on the same Wi‑Fi/LAN. '
              'Copy the IP above, or use Find Counter on the tablet. '
              'License and release checks live in Studio → Release.',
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
