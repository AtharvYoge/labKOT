import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/release/release_models.dart';
import '../../release/app_release_info.dart';
import '../../services/release/diagnostics_service.dart';
import '../../services/release/license_service.dart';
import '../../services/release/onboarding_service.dart';

/// Studio surface for commercial release, license, and diagnostics.
class ReleasePanel extends StatefulWidget {
  const ReleasePanel({super.key});

  @override
  State<ReleasePanel> createState() => _ReleasePanelState();
}

class _ReleasePanelState extends State<ReleasePanel> {
  final _licenseController = TextEditingController();
  final _diagnostics = DiagnosticsService();
  ReleaseDiagnosticsSnapshot? _snap;
  bool _loading = true;
  String? _error;
  String? _activateMessage;

  @override
  void initState() {
    super.initState();
    unawaited(_reload());
  }

  @override
  void dispose() {
    _licenseController.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await LicenseService.instance.initialize();
      await OnboardingService.instance.initialize();
      final snap = await _diagnostics.collect();
      if (!mounted) return;
      setState(() {
        _snap = snap;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _activate() async {
    final result =
        await LicenseService.instance.activate(_licenseController.text);
    if (!mounted) return;
    setState(() {
      _activateMessage = result.isActive
          ? 'License activated (${result.fingerprint})'
          : (result.notes ?? 'Activation failed');
    });
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_loading && _snap == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(child: Text(_error!));
    }
    final snap = _snap!;
    final license = snap.license;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Release & Licensing',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Commercial packaging hooks — does not change floor workflows.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.verified_outlined),
                title: Text(AppReleaseInfo.productName),
                subtitle: Text(
                  '${AppReleaseInfo.displayVersion} · ${AppReleaseInfo.channelLabel}',
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.fingerprint),
                title: const Text('Bundle ID'),
                subtitle: Text(AppReleaseInfo.bundleId),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.support_agent_outlined),
                title: const Text('Support'),
                subtitle: Text(AppReleaseInfo.supportEmail),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('License', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(
                  'Status: ${license.status.name}'
                  '${license.licenseKeyMasked != null ? ' · ${license.licenseKeyMasked}' : ''}',
                ),
                if (LicenseService.instance.licensingEnabled) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _licenseController,
                    decoration: const InputDecoration(
                      labelText: 'License key',
                      hintText: 'LK-XXXX-XXXX-XXXX',
                      border: OutlineInputBorder(),
                    ),
                    textCapitalization: TextCapitalization.characters,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      FilledButton(
                        onPressed: _activate,
                        child: const Text('Activate'),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () async {
                          await LicenseService.instance.clearLicense();
                          await _reload();
                        },
                        child: const Text('Clear'),
                      ),
                    ],
                  ),
                  if (_activateMessage != null) ...[
                    const SizedBox(height: 8),
                    Text(_activateMessage!),
                  ],
                ] else
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Enable Commercial Licensing in Features to enforce '
                      'offline entitlements.',
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                title: const Text('Release checks'),
                trailing: IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: _reload,
                ),
              ),
              for (final check in snap.checks) ...[
                const Divider(height: 1),
                ListTile(
                  leading: Icon(
                    check.severity == ReleaseCheckSeverity.pass
                        ? Icons.check_circle_outline
                        : check.severity == ReleaseCheckSeverity.warn
                            ? Icons.warning_amber_outlined
                            : Icons.error_outline,
                    color: check.severity == ReleaseCheckSeverity.pass
                        ? Colors.teal
                        : check.severity == ReleaseCheckSeverity.warn
                            ? Colors.orange.shade800
                            : theme.colorScheme.error,
                  ),
                  title: Text(check.title),
                  subtitle: Text(check.detail),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.bug_report_outlined),
            title: const Text('Copy diagnostics JSON'),
            subtitle: Text(
              'Config v${snap.configurationVersion} · DB v${snap.dbVersion}'
              '${snap.fleetSummary != null ? ' · ${snap.fleetSummary}' : ''}',
            ),
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: snap.toPrettyJson()));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Diagnostics copied')),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.restart_alt),
            title: const Text('Reset onboarding'),
            subtitle: Text(
              OnboardingService.instance.progress.isDone
                  ? 'Completed / skipped — tap to show again'
                  : 'Not completed',
            ),
            onTap: () async {
              await OnboardingService.instance.reset();
              await _reload();
            },
          ),
        ),
      ],
    );
  }
}
