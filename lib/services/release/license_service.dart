import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'dart:convert';

import '../../models/release/release_models.dart';
import '../../release/app_release_info.dart';
import '../configuration/configuration_service.dart';
import 'release_state_store.dart';

/// Offline license hooks — does not alter OrderService / payment / Runtime.
///
/// When `commercialLicensing` is off, [allowsCommercialFeatures] is always true.
class LicenseService extends ChangeNotifier {
  LicenseService._({
    ReleaseStateStore? store,
    ConfigurationService? configuration,
  })  : _store = store ?? ReleaseStateStore.instance,
        _configuration = configuration ?? ConfigurationService.instance;

  static final LicenseService instance = LicenseService._();

  @visibleForTesting
  factory LicenseService.testing({
    ReleaseStateStore? store,
    ConfigurationService? configuration,
  }) {
    return LicenseService._(store: store, configuration: configuration);
  }

  final ReleaseStateStore _store;
  final ConfigurationService _configuration;
  bool _ready = false;

  LicenseEntitlement get entitlement => _store.license;

  bool get licensingEnabled =>
      _configuration.features.isEnabled('commercialLicensing');

  bool get allowsCommercialFeatures {
    if (!licensingEnabled) return true;
    return entitlement.isActive;
  }

  Future<void> initialize() async {
    await _store.ensureLoaded();
    _ready = true;
    notifyListeners();
  }

  bool get isReady => _ready;

  /// Activates a local license key (format: `LK-XXXX-XXXX-XXXX`).
  Future<LicenseEntitlement> activate(String rawKey) async {
    await _store.ensureLoaded();
    final key = rawKey.trim().toUpperCase();
    if (!_looksValidKey(key)) {
      final invalid = LicenseEntitlement(
        status: LicenseStatus.invalid,
        licenseKeyMasked: _mask(key),
        notes: 'Expected format LK-XXXX-XXXX-XXXX',
      );
      await _store.saveLicense(invalid);
      notifyListeners();
      return invalid;
    }

    final fingerprint = _fingerprint(key);
    final active = LicenseEntitlement(
      status: LicenseStatus.active,
      licenseKeyMasked: _mask(key),
      fingerprint: fingerprint,
      plan: 'standard',
      activatedAt: DateTime.now(),
      seatLimit: 5,
      notes: 'Local offline entitlement',
    );
    await _store.saveLicense(active);
    notifyListeners();
    return active;
  }

  Future<void> clearLicense() async {
    await _store.saveLicense(LicenseEntitlement.unlicensed());
    notifyListeners();
  }

  static bool _looksValidKey(String key) {
    final re = RegExp(r'^LK-[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$');
    return re.hasMatch(key);
  }

  static String _mask(String key) {
    if (key.length < 8) return '••••';
    return '${key.substring(0, 3)}••••${key.substring(key.length - 4)}';
  }

  static String _fingerprint(String key) {
    final bytes = utf8.encode('${AppReleaseInfo.licenseSalt}:$key');
    return sha256.convert(bytes).toString().substring(0, 16);
  }

  @visibleForTesting
  void resetForTesting() {
    _store.resetForTesting();
    _ready = false;
  }
}
