import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../models/configuration/configuration_sections.dart';
import '../../models/configuration/configuration_snapshot.dart';
import '../../models/configuration/location_profile.dart';
import '../network/network_debug_log.dart';
import 'database_service.dart';

/// Persists configuration sections + version meta on the billing master.
class ConfigurationRepository {
  Future<DatabaseExecutor> _db() async => DatabaseService.instance.database;

  /// Seeds defaults when the restaurant has never been configured.
  Future<void> ensureDefaults() async {
    final db = await DatabaseService.instance.database;
    await db.transaction((txn) async {
      final meta = await txn.query('configuration_meta', limit: 1);
      if (meta.isNotEmpty) return;

      final now = DateTime.now().millisecondsSinceEpoch;
      final snapshot = ConfigurationSnapshot.defaults(version: 1);
      await txn.insert('configuration_meta', {
        'id': 1,
        'configuration_version': snapshot.configurationVersion,
        'updated_at': now,
        'location_id': snapshot.effectiveLocationId,
        'brand_configuration_version': snapshot.configurationVersion,
        'location_configuration_version': snapshot.configurationVersion,
      });
      await _writeAllSections(txn, snapshot, now);
    });
  }

  Future<ConfigurationSnapshot> loadSnapshot() async {
    await ensureDefaults();
    final db = await _db();
    final metaRows = await db.query('configuration_meta', limit: 1);
    final meta = metaRows.first;
    final version = (meta['configuration_version'] as int?) ?? 1;
    final updatedAt = DateTime.fromMillisecondsSinceEpoch(
      meta['updated_at'] as int,
    );
    final locationRaw = meta['location_id']?.toString();
    final brandVer = (meta['brand_configuration_version'] as num?)?.toInt();
    final locationVer =
        (meta['location_configuration_version'] as num?)?.toInt();

    final sectionRows = await db.query('configuration_sections');
    final byKey = <String, Map<String, dynamic>>{};
    for (final row in sectionRows) {
      final key = row['section_key'] as String;
      byKey[key] = _decodeSectionPayload(key, row['payload_json']);
    }

    final locations = LocationsConfiguration.fromJson(
      byKey[ConfigurationSectionKey.locations] ?? const {},
    );

    return ConfigurationSnapshot(
      configurationVersion: version,
      updatedAt: updatedAt,
      locationId: (locationRaw == null || locationRaw.isEmpty)
          ? locations.activeId
          : locationRaw,
      brandConfigurationVersion: brandVer,
      locationConfigurationVersion: locationVer,
      restaurant: RestaurantConfiguration.fromJson(
        byKey[ConfigurationSectionKey.restaurant] ?? const {},
      ),
      branding: BrandingConfiguration.fromJson(
        byKey[ConfigurationSectionKey.branding] ?? const {},
      ),
      features: FeatureConfiguration.fromJson(
        byKey[ConfigurationSectionKey.features] ?? const {},
      ),
      entities: EntityConfiguration.fromJson(
        byKey[ConfigurationSectionKey.entities] ?? const {},
      ),
      workflow: WorkflowConfiguration.fromJson(
        byKey[ConfigurationSectionKey.workflow] ?? const {},
      ),
      dashboard: DashboardConfiguration.fromJson(
        byKey[ConfigurationSectionKey.dashboard] ?? const {},
      ),
      receipt: ReceiptConfiguration.fromJson(
        byKey[ConfigurationSectionKey.receipt] ?? const {},
      ),
      waiter: WaiterConfiguration.fromJson(
        byKey[ConfigurationSectionKey.waiter] ?? const {},
      ),
      counter: CounterConfiguration.fromJson(
        byKey[ConfigurationSectionKey.counter] ?? const {},
      ),
      printers: PrinterPreferences.fromJson(
        byKey[ConfigurationSectionKey.printers] ?? const {},
      ),
      quikot: QuikotDevicePreferences.fromJson(
        byKey[ConfigurationSectionKey.quikot] ?? const {},
      ),
      locations: locations,
    );
  }

  Future<int> readVersion() async {
    await ensureDefaults();
    final db = await _db();
    final rows = await db.query('configuration_meta', limit: 1);
    return (rows.first['configuration_version'] as int?) ?? 1;
  }

  /// Replaces one section and bumps [configuration_version] atomically.
  Future<ConfigurationSnapshot> saveSection({
    required String sectionKey,
    required Map<String, dynamic> payload,
  }) async {
    final db = await DatabaseService.instance.database;
    await db.transaction((txn) async {
      final meta = await txn.query('configuration_meta', limit: 1);
      final current = (meta.first['configuration_version'] as int?) ?? 1;
      final next = current + 1;
      final now = DateTime.now().millisecondsSinceEpoch;
      final scope = LocationSectionOwnership.scopeFor(sectionKey);
      var brandVer =
          (meta.first['brand_configuration_version'] as num?)?.toInt() ??
              current;
      var locationVer =
          (meta.first['location_configuration_version'] as num?)?.toInt() ??
              current;
      if (scope == LocationSectionScope.brand) {
        brandVer = next;
      } else {
        locationVer = next;
      }

      await txn.insert(
        'configuration_sections',
        {
          'section_key': sectionKey,
          'payload_json': jsonEncode(payload),
          'updated_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      final metaUpdate = <String, Object?>{
        'configuration_version': next,
        'updated_at': now,
        'brand_configuration_version': brandVer,
        'location_configuration_version': locationVer,
      };
      if (sectionKey == ConfigurationSectionKey.locations) {
        final locs = LocationsConfiguration.fromJson(payload);
        metaUpdate['location_id'] = locs.activeId;
      }

      await txn.update(
        'configuration_meta',
        metaUpdate,
        where: 'id = ?',
        whereArgs: [1],
      );
    });
    return loadSnapshot();
  }

  /// Replaces the entire snapshot (used by Studio import / tests).
  Future<ConfigurationSnapshot> saveSnapshot(
    ConfigurationSnapshot snapshot, {
    bool bumpVersion = true,
  }) async {
    final db = await DatabaseService.instance.database;
    await db.transaction((txn) async {
      final meta = await txn.query('configuration_meta', limit: 1);
      final current = meta.isEmpty
          ? 0
          : ((meta.first['configuration_version'] as int?) ?? 0);
      final next = bumpVersion
          ? current + 1
          : snapshot.configurationVersion;
      final now = DateTime.now().millisecondsSinceEpoch;
      final brandVer = snapshot.brandConfigurationVersion ?? next;
      final locationVer = snapshot.locationConfigurationVersion ?? next;
      final locationId = snapshot.effectiveLocationId;

      final metaValues = {
        'configuration_version': next,
        'updated_at': now,
        'location_id': locationId,
        'brand_configuration_version': brandVer,
        'location_configuration_version': locationVer,
      };

      if (meta.isEmpty) {
        await txn.insert('configuration_meta', {
          'id': 1,
          ...metaValues,
        });
      } else {
        await txn.update(
          'configuration_meta',
          metaValues,
          where: 'id = ?',
          whereArgs: [1],
        );
      }
      await _writeAllSections(
        txn,
        snapshot.copyWith(
          configurationVersion: next,
          locationId: locationId,
          brandConfigurationVersion: brandVer,
          locationConfigurationVersion: locationVer,
        ),
        now,
      );
    });
    return loadSnapshot();
  }

  Future<void> _writeAllSections(
    DatabaseExecutor db,
    ConfigurationSnapshot snapshot,
    int now,
  ) async {
    final payloads = <String, Map<String, dynamic>>{
      ConfigurationSectionKey.restaurant: snapshot.restaurant.toJson(),
      ConfigurationSectionKey.branding: snapshot.branding.toJson(),
      ConfigurationSectionKey.features: snapshot.features.toJson(),
      ConfigurationSectionKey.entities: snapshot.entities.toJson(),
      ConfigurationSectionKey.workflow: snapshot.workflow.toJson(),
      ConfigurationSectionKey.dashboard: snapshot.dashboard.toJson(),
      ConfigurationSectionKey.receipt: snapshot.receipt.toJson(),
      ConfigurationSectionKey.waiter: snapshot.waiter.toJson(),
      ConfigurationSectionKey.counter: snapshot.counter.toJson(),
      ConfigurationSectionKey.printers: snapshot.printers.toJson(),
      ConfigurationSectionKey.quikot: snapshot.quikot.toJson(),
      ConfigurationSectionKey.locations: snapshot.locations.toJson(),
    };
    for (final entry in payloads.entries) {
      await db.insert(
        'configuration_sections',
        {
          'section_key': entry.key,
          'payload_json': jsonEncode(entry.value),
          'updated_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  Map<String, dynamic> _decodeSectionPayload(String sectionKey, Object? payload) {
    if (payload is! String || payload.trim().isEmpty) return const {};
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (e) {
      NetworkDebugLog.error(
        'Corrupt configuration section "$sectionKey"; using defaults',
        error: e,
      );
    }
    return const {};
  }
}
