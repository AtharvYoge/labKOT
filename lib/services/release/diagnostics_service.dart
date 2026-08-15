import 'package:flutter/foundation.dart';

import '../../models/release/release_models.dart';
import '../../release/app_release_info.dart';
import '../configuration/configuration_service.dart';
import '../database/database_service.dart';
import '../hardware/device_fleet_service.dart';
import '../network/network_sync_status.dart';
import 'license_service.dart';
import 'onboarding_service.dart';
import 'release_validator.dart';

/// Read-only field diagnostics — aggregates existing services only.
class DiagnosticsService {
  DiagnosticsService({
    ConfigurationService? configuration,
    LicenseService? license,
    OnboardingService? onboarding,
    DeviceFleetService? fleet,
    NetworkSyncStatus? network,
  })  : _configuration = configuration ?? ConfigurationService.instance,
        _license = license ?? LicenseService.instance,
        _onboarding = onboarding ?? OnboardingService.instance,
        _fleet = fleet ?? DeviceFleetService.instance,
        _network = network ?? NetworkSyncStatus.instance;

  final ConfigurationService _configuration;
  final LicenseService _license;
  final OnboardingService _onboarding;
  final DeviceFleetService _fleet;
  final NetworkSyncStatus _network;

  Future<ReleaseDiagnosticsSnapshot> collect({DateTime? now}) async {
    await _license.initialize();
    await _onboarding.initialize();

    Map<String, Object?>? fleetDiag;
    try {
      fleetDiag = _fleet.toDiagnostics();
    } catch (_) {
      fleetDiag = null;
    }

    final checks = ReleaseValidator.run(
      channel: AppReleaseInfo.channel,
      strictRelease: AppReleaseInfo.strictRelease,
      licensingEnabled: _license.licensingEnabled,
      license: _license.entitlement,
      onboardingEnabled: _onboarding.featureEnabled,
      onboarding: _onboarding.progress,
      restaurantName: _configuration.restaurant.name,
      kitchenPrinter: _configuration.features.isEnabled('kitchenPrinter'),
      cloudBackup: _configuration.features.isEnabled('cloudBackup'),
      staffAuth: _configuration.features.isEnabled('staffAuth'),
    );

    final fleetMap = fleetDiag?['fleet'];
    String? fleetSummary;
    if (fleetMap is Map) {
      fleetSummary =
          'printers=${fleetMap['printerCount']} quikot=${fleetMap['quikotCount']} '
          'online=${fleetMap['online']}';
    }

    return ReleaseDiagnosticsSnapshot(
      asOf: now ?? DateTime.now(),
      release: AppReleaseInfo.toJson(),
      license: _license.entitlement,
      onboarding: _onboarding.progress,
      platform: kIsWeb ? 'web' : defaultTargetPlatform.name,
      configurationVersion: _configuration.configurationVersion,
      dbVersion: DatabaseService.dbVersion,
      featureFlags: Map<String, bool>.from(_configuration.features.flags),
      checks: checks,
      fleetSummary: fleetSummary,
      serverRunning: _network.serverRunning,
      websocketClients: _network.websocketClientCount,
      locationId: _configuration.activeLocationId,
    );
  }
}
