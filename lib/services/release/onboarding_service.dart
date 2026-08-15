import 'package:flutter/foundation.dart';

import '../../models/release/release_models.dart';
import '../configuration/configuration_service.dart';
import 'release_state_store.dart';

/// First-run onboarding for the billing master (feature-flagged).
class OnboardingService extends ChangeNotifier {
  OnboardingService._({
    ReleaseStateStore? store,
    ConfigurationService? configuration,
  })  : _store = store ?? ReleaseStateStore.instance,
        _configuration = configuration ?? ConfigurationService.instance;

  static final OnboardingService instance = OnboardingService._();

  @visibleForTesting
  factory OnboardingService.testing({
    ReleaseStateStore? store,
    ConfigurationService? configuration,
  }) {
    return OnboardingService._(store: store, configuration: configuration);
  }

  final ReleaseStateStore _store;
  final ConfigurationService _configuration;

  OnboardingProgress get progress => _store.onboarding;

  bool get featureEnabled =>
      _configuration.features.isEnabled('firstRunOnboarding');

  /// Show gate only when flag on and checklist incomplete.
  bool get shouldShowOnboarding => featureEnabled && !progress.isDone;

  Future<void> initialize() async {
    await _store.ensureLoaded();
    notifyListeners();
  }

  Future<void> markRestaurantNamed() async {
    await _update(progress.copyWith(restaurantNamed: true));
  }

  Future<void> markLanNoted() async {
    await _update(progress.copyWith(lanNoted: true));
  }

  Future<void> markFeaturesReviewed() async {
    await _update(progress.copyWith(featuresReviewed: true));
  }

  Future<void> complete() async {
    await _update(
      progress.copyWith(
        completed: true,
        skipped: false,
        completedAt: DateTime.now(),
      ),
    );
  }

  Future<void> skip() async {
    await _update(
      progress.copyWith(
        skipped: true,
        completed: false,
        completedAt: DateTime.now(),
      ),
    );
  }

  Future<void> reset() async {
    await _update(OnboardingProgress.fresh());
  }

  Future<void> _update(OnboardingProgress next) async {
    await _store.saveOnboarding(next);
    notifyListeners();
  }

  @visibleForTesting
  void resetForTesting() {
    _store.resetForTesting();
  }
}
