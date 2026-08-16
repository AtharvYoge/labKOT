import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../models/release/release_models.dart';

/// Persists license + onboarding outside ConfigurationService / ledger.
///
/// File-backed on IO platforms; in-memory on web / when overridden for tests.
class ReleaseStateStore {
  ReleaseStateStore._();
  static final ReleaseStateStore instance = ReleaseStateStore._();

  static Directory? _testDirectory;
  LicenseEntitlement _license = LicenseEntitlement.unlicensed();
  OnboardingProgress _onboarding = OnboardingProgress.fresh();
  bool _loaded = false;

  LicenseEntitlement get license => _license;
  OnboardingProgress get onboarding => _onboarding;

  @visibleForTesting
  static void overrideDirectoryForTesting(Directory? directory) {
    _testDirectory = directory;
    instance._loaded = false;
  }

  void resetForTesting() {
    _license = LicenseEntitlement.unlicensed();
    _onboarding = OnboardingProgress.fresh();
    _loaded = false;
  }

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    if (kIsWeb) return;
    try {
      final file = await _file();
      if (file == null || !await file.exists()) return;
      final raw = jsonDecode(await file.readAsString());
      if (raw is! Map) return;
      final map = Map<String, dynamic>.from(raw);
      final lic = map['license'];
      if (lic is Map) {
        _license = LicenseEntitlement.fromJson(Map<String, dynamic>.from(lic));
      }
      final onb = map['onboarding'];
      if (onb is Map) {
        _onboarding = OnboardingProgress.fromJson(
          Map<String, dynamic>.from(onb),
        );
      }
    } catch (_) {
      // Corrupt file — keep defaults; do not block boot.
    }
  }

  Future<void> saveLicense(LicenseEntitlement entitlement) async {
    _license = entitlement;
    await _persist();
  }

  Future<void> saveOnboarding(OnboardingProgress progress) async {
    _onboarding = progress;
    await _persist();
  }

  Future<void> _persist() async {
    if (kIsWeb) return;
    try {
      final file = await _file();
      if (file == null) return;
      await file.parent.create(recursive: true);
      await file.writeAsString(
        jsonEncode({
          'license': _license.toJson(),
          'onboarding': _onboarding.toJson(),
        }),
      );
    } catch (_) {
      // Persistence failure must never break floor ops.
    }
  }

  Future<File?> _file() async {
    if (kIsWeb) return null;
    if (_testDirectory != null) {
      return File(p.join(_testDirectory!.path, 'labkot_release_state.json'));
    }
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, 'labkot_release_state.json'));
  }
}
