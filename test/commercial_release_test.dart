import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/models/release/release_models.dart';
import 'package:restaurant_pos/release/app_release_info.dart';
import 'package:restaurant_pos/services/release/license_service.dart';
import 'package:restaurant_pos/services/release/onboarding_service.dart';
import 'package:restaurant_pos/services/release/release_state_store.dart';
import 'package:restaurant_pos/services/release/release_validator.dart';
import 'package:restaurant_pos/studio/studio_section.dart';

void main() {
  group('AppReleaseInfo', () {
    test('exposes commercial identity defaults', () {
      expect(AppReleaseInfo.productName, 'LabKOT');
      expect(AppReleaseInfo.versionName, '1.0.0');
      expect(AppReleaseInfo.bundleId, 'com.labkot.pos');
      expect(AppReleaseInfo.toJson()['productName'], 'LabKOT');
    });
  });

  group('Feature flags', () {
    test('commercialLicensing and firstRunOnboarding default off', () {
      final f = FeatureConfiguration.defaults();
      expect(f.isEnabled('commercialLicensing'), isFalse);
      expect(f.isEnabled('firstRunOnboarding'), isFalse);
      expect(FeatureConfiguration.knownKeys, contains('commercialLicensing'));
      expect(FeatureConfiguration.knownKeys, contains('firstRunOnboarding'));
    });
  });

  group('StudioSection.release', () {
    test('is active', () {
      expect(StudioSection.release.isComingSoon, isFalse);
      expect(StudioSectionX.activeSections, contains(StudioSection.release));
      expect(StudioSection.release.label, 'Release');
    });
  });

  group('ReleaseValidator', () {
    test('fails license in production when licensing on and inactive', () {
      final checks = ReleaseValidator.run(
        channel: 'production',
        strictRelease: true,
        licensingEnabled: true,
        license: LicenseEntitlement.unlicensed(),
        onboardingEnabled: false,
        onboarding: OnboardingProgress.fresh(),
        restaurantName: 'Spice Hub',
        kitchenPrinter: true,
        cloudBackup: false,
        staffAuth: true,
      );
      expect(ReleaseValidator.hasBlockingFailures(checks), isTrue);
      expect(
        checks.any((c) => c.id == 'license' && c.severity == ReleaseCheckSeverity.fail),
        isTrue,
      );
    });

    test('passes open mode without license', () {
      final checks = ReleaseValidator.run(
        channel: 'dev',
        strictRelease: false,
        licensingEnabled: false,
        license: LicenseEntitlement.unlicensed(),
        onboardingEnabled: false,
        onboarding: OnboardingProgress.fresh(),
        restaurantName: 'Spice Hub',
        kitchenPrinter: true,
        cloudBackup: false,
        staffAuth: false,
      );
      expect(ReleaseValidator.hasBlockingFailures(checks), isFalse);
    });
  });

  group('LicenseService + store', () {
    late Directory tmp;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('labkot_release_');
      ReleaseStateStore.overrideDirectoryForTesting(tmp);
      ReleaseStateStore.instance.resetForTesting();
      LicenseService.instance.resetForTesting();
    });

    tearDown(() async {
      ReleaseStateStore.overrideDirectoryForTesting(null);
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });

    test('activates valid key and persists', () async {
      final svc = LicenseService.instance;
      await svc.initialize();
      final result = await svc.activate('LK-ABCD-EFGH-IJKL');
      expect(result.isActive, isTrue);
      expect(result.fingerprint, isNotNull);

      ReleaseStateStore.instance.resetForTesting();
      await ReleaseStateStore.instance.ensureLoaded();
      expect(ReleaseStateStore.instance.license.isActive, isTrue);
    });

    test('rejects malformed key', () async {
      final svc = LicenseService.instance;
      await svc.initialize();
      final result = await svc.activate('not-a-key');
      expect(result.status, LicenseStatus.invalid);
    });
  });

  group('OnboardingService', () {
    late Directory tmp;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('labkot_onb_');
      ReleaseStateStore.overrideDirectoryForTesting(tmp);
      ReleaseStateStore.instance.resetForTesting();
      OnboardingService.instance.resetForTesting();
    });

    tearDown(() async {
      ReleaseStateStore.overrideDirectoryForTesting(null);
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });

    test('complete marks done', () async {
      final onb = OnboardingService.instance;
      await onb.initialize();
      expect(onb.progress.isDone, isFalse);
      await onb.complete();
      expect(onb.progress.isDone, isTrue);
    });
  });
}
