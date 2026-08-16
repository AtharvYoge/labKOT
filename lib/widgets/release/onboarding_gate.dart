import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/configuration/configuration_service.dart';
import '../../services/network/server_config.dart';
import '../../services/release/onboarding_service.dart';
import '../../release/app_release_info.dart';
import '../branding/labkot_loading.dart';

/// First-run checklist overlay for Counter when `firstRunOnboarding` is on.
class OnboardingGate extends StatefulWidget {
  const OnboardingGate({super.key, required this.child});

  final Widget child;

  @override
  State<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends State<OnboardingGate> {
  final _nameController = TextEditingController();
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    unawaited(_boot());
  }

  Future<void> _boot() async {
    await OnboardingService.instance.initialize();
    final name = ConfigurationService.instance.restaurant.name;
    if (name.isNotEmpty && name != 'LabKOT Restaurant') {
      _nameController.text = name;
    }
    if (mounted) setState(() => _ready = true);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    final config = ConfigurationService.instance;
    await config.updateRestaurant(config.restaurant.copyWith(name: name));
    await OnboardingService.instance.markRestaurantNamed();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        OnboardingService.instance,
        ConfigurationService.instance,
      ]),
      builder: (context, _) {
        if (!_ready) {
          return const LabkotLoading.screen(caption: 'Starting Counter');
        }
        if (!OnboardingService.instance.shouldShowOnboarding) {
          return widget.child;
        }

        final progress = OnboardingService.instance.progress;
        final theme = Theme.of(context);

        return Scaffold(
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: ListView(
                  padding: const EdgeInsets.all(28),
                  children: [
                    Text(
                      'Welcome to ${AppReleaseInfo.productName}',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Quick setup for this billing master. Floor workflows stay '
                      'unchanged — you can skip and configure later in Studio.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 24),
                    _StepCard(
                      done: progress.restaurantNamed,
                      title: '1. Restaurant name',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _nameController,
                            decoration: const InputDecoration(
                              labelText: 'Display name',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: FilledButton(
                              onPressed: _saveName,
                              child: const Text('Save name'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _StepCard(
                      done: progress.lanNoted,
                      title: '2. LAN master',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'This Counter owns SQLite and serves '
                            'http://${ServerConfig.host}:${ServerConfig.port}. '
                            'Start Waiter/Kitchen after Counter is online.',
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () async {
                              await OnboardingService.instance.markLanNoted();
                            },
                            child: const Text('Got it'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _StepCard(
                      done: progress.featuresReviewed,
                      title: '3. Features for pilot',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'In Studio → Features, enable kitchenPrinter for KOT, '
                            'staffAuth for PINs, and commercialLicensing only when '
                            'you have a license key.',
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () async {
                              await OnboardingService.instance
                                  .markFeaturesReviewed();
                            },
                            child: const Text('Reviewed'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        FilledButton(
                          onPressed: () async {
                            await OnboardingService.instance.complete();
                          },
                          child: const Text('Finish'),
                        ),
                        const SizedBox(width: 12),
                        TextButton(
                          onPressed: () async {
                            await OnboardingService.instance.skip();
                          },
                          child: const Text('Skip for now'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppReleaseInfo.displayVersion,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.done,
    required this.title,
    required this.child,
  });

  final bool done;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  done ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: done ? Colors.teal : null,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}
