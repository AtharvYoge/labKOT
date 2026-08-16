import '../../models/release/release_models.dart';

/// Pure production-readiness checks (no I/O). Used by diagnostics + tests.
abstract final class ReleaseValidator {
  static List<ReleaseCheckResult> run({
    required String channel,
    required bool strictRelease,
    required bool licensingEnabled,
    required LicenseEntitlement license,
    required bool onboardingEnabled,
    required OnboardingProgress onboarding,
    required String restaurantName,
    required bool kitchenPrinter,
    required bool cloudBackup,
    required bool staffAuth,
  }) {
    final checks = <ReleaseCheckResult>[];

    final prod = channel == 'production';
    checks.add(
      ReleaseCheckResult(
        id: 'channel',
        title: 'Release channel',
        severity: prod || !strictRelease
            ? ReleaseCheckSeverity.pass
            : ReleaseCheckSeverity.warn,
        detail: 'Channel is "$channel"',
      ),
    );

    final nameOk =
        restaurantName.trim().isNotEmpty &&
        restaurantName.trim() != 'LabKOT Restaurant' &&
        restaurantName.trim() != 'My Restaurant';
    checks.add(
      ReleaseCheckResult(
        id: 'restaurant_name',
        title: 'Restaurant profile',
        severity: nameOk
            ? ReleaseCheckSeverity.pass
            : ReleaseCheckSeverity.warn,
        detail: nameOk
            ? 'Restaurant name set ($restaurantName)'
            : 'Update restaurant name in Studio before commercial install',
      ),
    );

    if (licensingEnabled) {
      checks.add(
        ReleaseCheckResult(
          id: 'license',
          title: 'Commercial license',
          severity: license.isActive
              ? ReleaseCheckSeverity.pass
              : (strictRelease || prod
                    ? ReleaseCheckSeverity.fail
                    : ReleaseCheckSeverity.warn),
          detail: license.isActive
              ? 'Active (${license.plan})'
              : 'commercialLicensing on but license not active',
        ),
      );
    } else {
      checks.add(
        const ReleaseCheckResult(
          id: 'license',
          title: 'Commercial license',
          severity: ReleaseCheckSeverity.pass,
          detail: 'commercialLicensing off — open mode',
        ),
      );
    }

    if (onboardingEnabled && !onboarding.isDone) {
      checks.add(
        const ReleaseCheckResult(
          id: 'onboarding',
          title: 'First-run onboarding',
          severity: ReleaseCheckSeverity.warn,
          detail: 'Onboarding incomplete on this install',
        ),
      );
    } else {
      checks.add(
        ReleaseCheckResult(
          id: 'onboarding',
          title: 'First-run onboarding',
          severity: ReleaseCheckSeverity.pass,
          detail: onboardingEnabled
              ? 'Onboarding complete'
              : 'firstRunOnboarding off',
        ),
      );
    }

    checks.add(
      ReleaseCheckResult(
        id: 'kitchen_printer',
        title: 'Kitchen printer flag',
        severity: kitchenPrinter
            ? ReleaseCheckSeverity.pass
            : ReleaseCheckSeverity.warn,
        detail: kitchenPrinter
            ? 'kitchenPrinter enabled'
            : 'KOT hardware flag off — enable for floor printing',
      ),
    );

    checks.add(
      ReleaseCheckResult(
        id: 'staff_auth',
        title: 'Staff Auth',
        severity: staffAuth || !prod
            ? ReleaseCheckSeverity.pass
            : ReleaseCheckSeverity.warn,
        detail: staffAuth
            ? 'staffAuth enabled'
            : 'Consider enabling staffAuth for production LAN',
      ),
    );

    checks.add(
      ReleaseCheckResult(
        id: 'cloud_backup',
        title: 'Cloud backup',
        severity: ReleaseCheckSeverity.pass,
        detail: cloudBackup
            ? 'cloudBackup enabled (optional)'
            : 'cloudBackup off (offline-first default)',
      ),
    );

    return checks;
  }

  static bool hasBlockingFailures(List<ReleaseCheckResult> checks) {
    return checks.any((c) => c.severity == ReleaseCheckSeverity.fail);
  }
}
