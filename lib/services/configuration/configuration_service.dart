import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../models/auth/staff_role.dart';
import '../../models/configuration/configuration_sections.dart';
import '../../models/configuration/configuration_snapshot.dart';
import '../../models/configuration/location_config_merger.dart';
import '../../models/configuration/location_profile.dart';
import '../../runtime/runtime_bootstrap.dart';
import '../auth/auth_guard.dart';
import '../cloud/cloud_backup_service.dart';
import '../database/configuration_repository.dart';
import '../network/network_debug_log.dart';
import '../network/server_config.dart';
import '../network/websocket_service.dart';

/// Central configuration engine.
///
/// Apps → [ConfigurationService] → (master) [ConfigurationRepository] → SQLite
/// Clients pull via HTTP and apply into the in-memory cache when version grows.
///
/// Multi-location: when `multiLocation` is enabled, [bindLocation] and
/// [applyBrandFromCloud] merge brand/location slices. LAN workflows still use
/// one resolved [snapshot] — orders/tables/kitchen stay site-local.
class ConfigurationService extends ChangeNotifier {
  ConfigurationService._({ConfigurationRepository? repository})
      : _repository = repository ?? ConfigurationRepository();

  static final ConfigurationService instance = ConfigurationService._();

  @visibleForTesting
  factory ConfigurationService.testing(ConfigurationRepository repository) {
    return ConfigurationService._(repository: repository);
  }

  /// Resets the singleton cache (unit tests).
  @visibleForTesting
  static void resetInstanceForTesting() {
    instance.resetForTesting();
  }

  final ConfigurationRepository _repository;
  ConfigurationSnapshot _cache = ConfigurationSnapshot.defaults();
  bool _initialized = false;
  bool _isOwner = false;
  bool _clientCacheEnabled = false;

  ConfigurationSnapshot get snapshot => _cache;
  int get configurationVersion => _cache.configurationVersion;
  bool get isInitialized => _initialized;

  RestaurantConfiguration get restaurant => _cache.restaurant;

  /// Fractional GST/VAT rate from Studio restaurant configuration.
  double get taxRate => restaurant.taxRate;

  BrandingConfiguration get branding => _cache.branding;
  FeatureConfiguration get features => _cache.features;
  EntityConfiguration get entities => _cache.entities;
  WorkflowConfiguration get workflow => _cache.workflow;
  DashboardConfiguration get dashboard => _cache.dashboard;
  ReceiptConfiguration get receipt => _cache.receipt;
  WaiterConfiguration get waiter => _cache.waiter;
  CounterConfiguration get counter => _cache.counter;
  PrinterPreferences get printers => _cache.printers;
  QuikotDevicePreferences get quikot => _cache.quikot;
  LocationsConfiguration get locations => _cache.locations;

  /// Active site id for cloud envelopes (`default` when single-site).
  LocationId get activeLocationId => _cache.effectiveLocationId;

  bool get multiLocationEnabled => features.isEnabled('multiLocation');
  bool get staffAuthEnabled => features.isEnabled('staffAuth');

  /// [isOwner] true on billing master / local tests (SQLite authority).
  Future<void> initialize({required bool isOwner}) async {
    _isOwner = isOwner;
    _clientCacheEnabled = !isOwner;
    try {
      if (isOwner) {
        await _repository.ensureDefaults();
        _cache = await _repository.loadSnapshot();
      } else {
        // Last synced snapshot when present; defaults until first successful sync.
        _cache = await _loadClientCacheOrDefaults();
      }
    } catch (e, st) {
      NetworkDebugLog.error(
        'Configuration load failed; using defaults',
        error: e,
        stackTrace: st,
      );
      _cache = ConfigurationSnapshot.defaults();
    }
    _initialized = true;
    _invalidateRuntimeCache();
    notifyListeners();
  }

  Future<ConfigurationSnapshot> _loadClientCacheOrDefaults() async {
    try {
      return await _repository.loadSnapshot();
    } catch (e, st) {
      NetworkDebugLog.error(
        'Client configuration cache unavailable; using defaults',
        error: e,
        stackTrace: st,
      );
      return ConfigurationSnapshot.defaults();
    }
  }

  /// Bind this edge to a location profile (no-op when multi-location is off).
  ///
  /// Does not alter orders/tables — only configuration identity + registry.
  Future<ConfigurationSnapshot> bindLocation(
    LocationId locationId, {
    String? displayName,
  }) async {
    _assertOwner();
    if (!multiLocationEnabled) {
      return _cache;
    }
    final normalized =
        locationId.trim().isEmpty ? LocationProfile.defaultId : locationId.trim();
    var registry = _cache.locations.bind(normalized);
    if (displayName != null && displayName.trim().isNotEmpty) {
      registry = registry.upsert(
        registry.activeProfile.copyWith(displayName: displayName.trim()),
      );
    }
    final next = _cache.copyWith(
      locationId: normalized,
      locations: registry,
      locationConfigurationVersion:
          (_cache.locationConfigurationVersion ?? _cache.configurationVersion) +
              1,
    );
    return replaceSnapshot(next, bumpVersion: true);
  }

  /// Merge shared brand config from cloud into the local location snapshot.
  ///
  /// Hardware (`printers` / `quikot`) and location-owned sections are preserved.
  /// No-op when `multiLocation` is disabled.
  Future<ConfigurationSnapshot> applyBrandFromCloud(
    ConfigurationSnapshot brandRemote, {
    int? brandConfigurationVersion,
  }) async {
    _assertOwner();
    if (!multiLocationEnabled) {
      return _cache;
    }
    final merged = LocationConfigMerger.mergeBrandAndLocation(
      brandBase: brandRemote,
      locationOverrides: _cache,
      localHardware: _cache,
      locationId: activeLocationId,
      brandConfigurationVersion: brandConfigurationVersion ??
          brandRemote.brandConfigurationVersion ??
          brandRemote.configurationVersion,
      locationConfigurationVersion: _cache.locationConfigurationVersion ??
          _cache.configurationVersion,
      configurationVersion: _cache.configurationVersion,
    );
    return replaceSnapshot(merged, bumpVersion: true);
  }

  /// Master: persist section, bump version, broadcast to LAN clients.
  Future<ConfigurationSnapshot> updateSection({
    required String sectionKey,
    required Map<String, dynamic> payload,
    String reason = 'section_updated',
  }) async {
    _assertOwner();
    _cache = await _repository.saveSection(
      sectionKey: sectionKey,
      payload: payload,
    );
    _invalidateRuntimeCache();
    notifyListeners();
    WebSocketService.instance.broadcastConfigurationUpdated(
      reason: reason,
      version: _cache.configurationVersion,
    );
    _enqueueCloudBackup();
    return _cache;
  }

  Future<ConfigurationSnapshot> updateRestaurant(
    RestaurantConfiguration value,
  ) {
    return updateSection(
      sectionKey: ConfigurationSectionKey.restaurant,
      payload: value.toJson(),
      reason: 'restaurant_updated',
    );
  }

  Future<ConfigurationSnapshot> updateBranding(BrandingConfiguration value) {
    return updateSection(
      sectionKey: ConfigurationSectionKey.branding,
      payload: value.toJson(),
      reason: 'branding_updated',
    );
  }

  Future<ConfigurationSnapshot> updateFeatures(FeatureConfiguration value) {
    return updateSection(
      sectionKey: ConfigurationSectionKey.features,
      payload: value.toJson(),
      reason: 'features_updated',
    );
  }

  Future<ConfigurationSnapshot> updateEntities(EntityConfiguration value) {
    return updateSection(
      sectionKey: ConfigurationSectionKey.entities,
      payload: value.toJson(),
      reason: 'entities_updated',
    );
  }

  Future<ConfigurationSnapshot> updateWaiter(WaiterConfiguration value) {
    return updateSection(
      sectionKey: ConfigurationSectionKey.waiter,
      payload: value.toJson(),
      reason: 'waiter_updated',
    );
  }

  Future<ConfigurationSnapshot> updateCounter(CounterConfiguration value) {
    return updateSection(
      sectionKey: ConfigurationSectionKey.counter,
      payload: value.toJson(),
      reason: 'counter_updated',
    );
  }

  Future<ConfigurationSnapshot> updateDashboard(DashboardConfiguration value) {
    return updateSection(
      sectionKey: ConfigurationSectionKey.dashboard,
      payload: value.toJson(),
      reason: 'dashboard_updated',
    );
  }

  Future<ConfigurationSnapshot> updateReceipt(ReceiptConfiguration value) {
    return updateSection(
      sectionKey: ConfigurationSectionKey.receipt,
      payload: value.toJson(),
      reason: 'receipt_updated',
    );
  }

  Future<ConfigurationSnapshot> updateWorkflow(WorkflowConfiguration value) {
    return updateSection(
      sectionKey: ConfigurationSectionKey.workflow,
      payload: value.toJson(),
      reason: 'workflow_updated',
    );
  }

  Future<ConfigurationSnapshot> updatePrinters(PrinterPreferences value) {
    return updateSection(
      sectionKey: ConfigurationSectionKey.printers,
      payload: value.toJson(),
      reason: 'printers_updated',
    );
  }

  Future<ConfigurationSnapshot> updateQuikot(QuikotDevicePreferences value) {
    return updateSection(
      sectionKey: ConfigurationSectionKey.quikot,
      payload: value.toJson(),
      reason: 'quikot_updated',
    );
  }

  Future<ConfigurationSnapshot> updateLocations(LocationsConfiguration value) {
    return updateSection(
      sectionKey: ConfigurationSectionKey.locations,
      payload: value.toJson(),
      reason: 'locations_updated',
    );
  }

  /// Persists a full draft snapshot in one version bump (Studio Save).
  Future<ConfigurationSnapshot> commitSnapshot(ConfigurationSnapshot draft) {
    return replaceSnapshot(draft, bumpVersion: true);
  }

  Future<ConfigurationSnapshot> replaceSnapshot(
    ConfigurationSnapshot snapshot, {
    bool bumpVersion = true,
  }) async {
    _assertOwner();
    _cache = await _repository.saveSnapshot(
      snapshot,
      bumpVersion: bumpVersion,
    );
    _invalidateRuntimeCache();
    notifyListeners();
    WebSocketService.instance.broadcastConfigurationUpdated(
      reason: 'snapshot_replaced',
      version: _cache.configurationVersion,
    );
    _enqueueCloudBackup();
    return _cache;
  }

  /// Applies [remote] only when its version is newer than the cache.
  ///
  /// Clients persist the snapshot locally so a restart still has last-known config.
  Future<bool> applyRemoteIfNewer(ConfigurationSnapshot remote) async {
    if (remote.configurationVersion <= _cache.configurationVersion) {
      return false;
    }
    _cache = remote;
    _initialized = true;
    _invalidateRuntimeCache();
    notifyListeners();
    NetworkDebugLog.sync(
      'Configuration applied — version ${remote.configurationVersion}',
    );
    if (_clientCacheEnabled) {
      try {
        await _repository.saveSnapshot(remote, bumpVersion: false);
      } catch (e, st) {
        NetworkDebugLog.error(
          'Client configuration cache persist failed',
          error: e,
          stackTrace: st,
        );
      }
    }
    return true;
  }

  /// Fetches configuration from billing master; applies if newer.
  Future<bool> syncFromServer({http.Client? httpClient}) async {
    final client = httpClient ?? http.Client();
    final ownedClient = httpClient == null;
    try {
      final versionUri = Uri.parse(
        'http://${ServerConfig.host}:${ServerConfig.port}/api/configuration/version',
      );
      final versionResponse = await client
          .get(versionUri)
          .timeout(const Duration(seconds: 5));
      if (versionResponse.statusCode == 200) {
        final body =
            jsonDecode(versionResponse.body) as Map<String, dynamic>;
        final remoteVersion = body['configurationVersion'] as int? ?? 0;
        if (remoteVersion <= _cache.configurationVersion && _initialized) {
          NetworkDebugLog.sync(
            'Configuration up to date (v$remoteVersion)',
          );
          return false;
        }
      }

      final uri = Uri.parse(
        'http://${ServerConfig.host}:${ServerConfig.port}/api/configuration',
      );
      final response =
          await client.get(uri).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) {
        throw StateError(
          'configuration sync failed: HTTP ${response.statusCode}',
        );
      }
      final remote = ConfigurationSnapshot.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
      return applyRemoteIfNewer(remote);
    } finally {
      if (ownedClient) client.close();
    }
  }

  /// Handles push event — optionally skips download when version unchanged.
  Future<void> onConfigurationUpdatedPush({
    required String reason,
    int? version,
  }) async {
    if (version != null && version <= _cache.configurationVersion) {
      NetworkDebugLog.sync(
        'Ignoring configuration_updated ($reason) — already at v$version',
      );
      return;
    }
    NetworkDebugLog.sync('configuration_updated ($reason) — syncing');
    await syncFromServer();
  }

  void _assertOwner() {
    if (!_isOwner) {
      throw StateError(
        'Configuration writes are only allowed on the billing master.',
      );
    }
    // Optional staff RBAC — open when staffAuth is off.
    AuthGuard.requireLocal(StaffPermission.configWrite);
  }

  void _invalidateRuntimeCache() {
    RuntimeBootstrap.onConfigurationChanged(
      configurationVersion: _cache.configurationVersion,
    );
  }

  void _enqueueCloudBackup() {
    // Fire-and-forget — never block Studio / LAN config writes.
    unawaited(
      CloudBackupService.instance.enqueueConfiguration(_cache),
    );
  }

  @visibleForTesting
  void resetForTesting() {
    _cache = ConfigurationSnapshot.defaults();
    _initialized = false;
    _isOwner = false;
    _clientCacheEnabled = false;
  }
}
