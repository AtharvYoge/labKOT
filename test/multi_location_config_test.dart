import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/models/configuration/configuration_snapshot.dart';
import 'package:restaurant_pos/models/configuration/location_config_merger.dart';
import 'package:restaurant_pos/models/configuration/location_profile.dart';
import 'package:restaurant_pos/services/cloud/cloud_backup_client.dart';
import 'package:restaurant_pos/services/cloud/cloud_backup_models.dart';
import 'package:restaurant_pos/services/cloud/cloud_backup_service.dart';
import 'package:restaurant_pos/services/configuration/configuration_service.dart';
import 'package:restaurant_pos/services/database/cloud_backup_outbox_repository.dart';
import 'package:restaurant_pos/services/database/database_service.dart';
import 'package:restaurant_pos/services/order_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/test_database.dart';

void main() {
  group('ConfigurationSnapshot location fields', () {
    test('JSON without locationId remains backward compatible', () {
      final legacy = {
        'configurationVersion': 3,
        'restaurant': {'name': 'Legacy Cafe'},
        'branding': <String, dynamic>{},
        'features': <String, dynamic>{},
        'entities': <String, dynamic>{},
        'workflow': <String, dynamic>{},
        'dashboard': <String, dynamic>{},
        'receipt': <String, dynamic>{},
        'waiter': <String, dynamic>{},
        'counter': <String, dynamic>{},
        'printers': <String, dynamic>{},
        'quikot': <String, dynamic>{},
      };
      final snap = ConfigurationSnapshot.fromJson(legacy);
      expect(snap.locationId, isNull);
      expect(snap.effectiveLocationId, LocationProfile.defaultId);
      expect(snap.configurationVersion, 3);
      expect(snap.restaurant.name, 'Legacy Cafe');

      final encoded = snap.toJson();
      expect(encoded.containsKey('locationId'), isFalse);
      expect(encoded['locations'], isA<Map>());
    });

    test('round-trips locationId and brand/location versions', () {
      final original = ConfigurationSnapshot.defaults(version: 2).copyWith(
        locationId: 'loc_bandra',
        brandConfigurationVersion: 10,
        locationConfigurationVersion: 4,
        locations: LocationsConfiguration(
          activeId: 'loc_bandra',
          profiles: const [
            LocationProfile(id: 'loc_bandra', displayName: 'Bandra'),
          ],
        ),
      );
      final restored = ConfigurationSnapshot.fromJson(original.toJson());
      expect(restored.locationId, 'loc_bandra');
      expect(restored.effectiveLocationId, 'loc_bandra');
      expect(restored.brandConfigurationVersion, 10);
      expect(restored.locationConfigurationVersion, 4);
      expect(restored.locations.activeId, 'loc_bandra');
    });

    test('multiLocation feature flag defaults off', () {
      final features = ConfigurationSnapshot.defaults().features;
      expect(features.flags.containsKey('multiLocation'), isTrue);
      expect(features.isEnabled('multiLocation'), isFalse);
    });
  });

  group('LocationSectionOwnership', () {
    test('brand / location / hardware matrix', () {
      expect(
        LocationSectionOwnership.scopeFor('branding'),
        LocationSectionScope.brand,
      );
      expect(
        LocationSectionOwnership.scopeFor('entities'),
        LocationSectionScope.brand,
      );
      expect(
        LocationSectionOwnership.scopeFor('features'),
        LocationSectionScope.brand,
      );
      expect(
        LocationSectionOwnership.scopeFor('dashboard'),
        LocationSectionScope.brand,
      );
      expect(
        LocationSectionOwnership.scopeFor('receipt'),
        LocationSectionScope.brand,
      );
      expect(
        LocationSectionOwnership.scopeFor('workflow'),
        LocationSectionScope.brand,
      );
      expect(
        LocationSectionOwnership.scopeFor('restaurant'),
        LocationSectionScope.location,
      );
      expect(
        LocationSectionOwnership.scopeFor('waiter'),
        LocationSectionScope.location,
      );
      expect(
        LocationSectionOwnership.scopeFor('counter'),
        LocationSectionScope.location,
      );
      expect(
        LocationSectionOwnership.scopeFor('printers'),
        LocationSectionScope.hardware,
      );
      expect(
        LocationSectionOwnership.scopeFor('quikot'),
        LocationSectionScope.hardware,
      );
    });
  });

  group('LocationConfigMerger', () {
    test('merges brand over location without touching hardware', () {
      final location = ConfigurationSnapshot.defaults(version: 5).copyWith(
        locationId: 'loc_bandra',
        restaurant:
            RestaurantConfiguration.defaults().copyWith(name: 'Bandra Site'),
        branding: BrandingConfiguration.defaults().copyWith(
          primaryBrandColor: '#111111',
        ),
        printers: PrinterPreferences.defaults().copyWith(
          defaultReceiptPrinterId: 'local-printer',
        ),
      );
      final brand = ConfigurationSnapshot.defaults(version: 20).copyWith(
        brandConfigurationVersion: 20,
        restaurant:
            RestaurantConfiguration.defaults().copyWith(name: 'Brand HQ'),
        branding: BrandingConfiguration.defaults().copyWith(
          primaryBrandColor: '#FF0000',
        ),
        printers: PrinterPreferences.defaults().copyWith(
          defaultReceiptPrinterId: 'brand-should-not-win',
        ),
        features: FeatureConfiguration.defaults().withFlag('tips', true),
      );

      final merged = LocationConfigMerger.mergeBrandAndLocation(
        brandBase: brand,
        locationOverrides: location,
      );

      expect(merged.restaurant.name, 'Bandra Site');
      expect(merged.branding.primaryBrandColor, '#FF0000');
      expect(merged.printers.defaultReceiptPrinterId, 'local-printer');
      expect(merged.locationId, 'loc_bandra');
      expect(merged.brandConfigurationVersion, 20);
    });

    test('location may only disable brand feature flags', () {
      final brand = ConfigurationSnapshot.defaults().copyWith(
        features: FeatureConfiguration.defaults()
            .withFlag('tips', true)
            .withFlag('discounts', false),
      );
      final location = ConfigurationSnapshot.defaults().copyWith(
        features: FeatureConfiguration.defaults()
            .withFlag('tips', false)
            .withFlag('discounts', true),
      );
      final merged = LocationConfigMerger.mergeBrandAndLocation(
        brandBase: brand,
        locationOverrides: location,
      );
      expect(merged.features.isEnabled('tips'), isFalse);
      expect(merged.features.isEnabled('discounts'), isFalse);
    });

    test('brandSlice and locationSlice project ownership', () {
      final full = ConfigurationSnapshot.defaults(version: 7).copyWith(
        locationId: 'loc_a',
        brandConfigurationVersion: 3,
        locationConfigurationVersion: 4,
        restaurant:
            RestaurantConfiguration.defaults().copyWith(name: 'Site A'),
        branding: BrandingConfiguration.defaults().copyWith(
          primaryBrandColor: '#ABCDEF',
        ),
      );
      final brand = LocationConfigMerger.brandSlice(full);
      expect(brand.branding.primaryBrandColor, '#ABCDEF');
      expect(brand.restaurant.name, isNot(equals('Site A')));

      final loc = LocationConfigMerger.locationSlice(full);
      expect(loc.restaurant.name, 'Site A');
      expect(loc.effectiveLocationId, 'loc_a');
    });
  });

  group('Schema migration v6 → v7', () {
    test('adds location meta columns without wiping data', () async {
      final dir = await Directory.systemTemp.createTemp('labkot_v7_');
      final path = p.join(dir.path, 'migrate.db');
      addTearDown(() async {
        await dir.delete(recursive: true);
      });

      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;

      final v6 = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 6,
          onCreate: (db, version) async {
            await DatabaseService.createV1OperationalSchema(db);
            await DatabaseService.createV2SalesLedgerSchema(db);
            await DatabaseService.createV3ConfigurationSchema(db);
            await DatabaseService.createV4OrderItemCategorySchema(db);
            await DatabaseService.createV5OrderItemCourseSchema(db);
            await DatabaseService.createV6CloudBackupSchema(db);
          },
        ),
      );
      // Re-create v3 without location columns to simulate pre-v7 install:
      // createV3 now includes columns on fresh create — drop and recreate meta.
      await v6.execute('DROP TABLE configuration_meta');
      await v6.execute('''
CREATE TABLE configuration_meta (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  configuration_version INTEGER NOT NULL DEFAULT 1,
  updated_at INTEGER NOT NULL
)
''');
      await v6.insert('configuration_meta', {
        'id': 1,
        'configuration_version': 9,
        'updated_at': 100,
      });
      await v6.insert('orders', {
        'order_id': 'keep-order',
        'table_number': 2,
        'notes': null,
        'order_status': 'newOrder',
        'created_at': 1,
        'ready_at': null,
        'dining_started_at': null,
        'bill_requested_at': null,
        'updated_at': 1,
      });
      await v6.close();

      final v7 = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 7,
          onUpgrade: (db, oldVersion, newVersion) async {
            if (oldVersion < 7) {
              await DatabaseService.createV7MultiLocationSchema(db);
            }
          },
        ),
      );

      final cols = await v7.rawQuery('PRAGMA table_info(configuration_meta)');
      final colNames = cols.map((r) => r['name']).toSet();
      expect(colNames, contains('location_id'));
      expect(colNames, contains('brand_configuration_version'));
      expect(colNames, contains('location_configuration_version'));

      final meta = await v7.query('configuration_meta');
      expect(meta.first['configuration_version'], 9);
      final orders = await v7.query('orders');
      expect(orders.first['order_id'], 'keep-order');
      await v7.close();
    });
  });

  group('ConfigurationService multi-location', () {
    setUpAll(configureTestDatabase);

    setUp(() async {
      await resetTestDatabase();
      final service =
          OrderService.local(enablePolling: false, resetOnStart: true);
      await service.initialized;
      service.dispose();
      ConfigurationService.resetInstanceForTesting();
      await ConfigurationService.instance.initialize(isOwner: true);
    });

    tearDown(() async {
      await CloudBackupService.instance.flushOnce();
      await CloudBackupService.instance.resetForTesting();
      ConfigurationService.resetInstanceForTesting();
    });

    test('bindLocation is no-op when multiLocation flag is off', () async {
      expect(ConfigurationService.instance.multiLocationEnabled, isFalse);
      final before = ConfigurationService.instance.activeLocationId;
      await ConfigurationService.instance.bindLocation(
        'loc_bandra',
        displayName: 'Bandra',
      );
      expect(ConfigurationService.instance.activeLocationId, before);
    });

    test('bindLocation updates registry when flag is on', () async {
      await ConfigurationService.instance.updateFeatures(
        ConfigurationService.instance.features.withFlag('multiLocation', true),
      );
      await ConfigurationService.instance.bindLocation(
        'loc_bandra',
        displayName: 'Bandra',
      );
      expect(ConfigurationService.instance.activeLocationId, 'loc_bandra');
      expect(
        ConfigurationService.instance.locations.activeProfile.displayName,
        'Bandra',
      );
      expect(
        ConfigurationService.instance.snapshot.locationId,
        'loc_bandra',
      );
    });

    test('applyBrandFromCloud preserves local restaurant and printers',
        () async {
      await ConfigurationService.instance.updateFeatures(
        ConfigurationService.instance.features.withFlag('multiLocation', true),
      );
      await ConfigurationService.instance.bindLocation('loc_bandra');
      await ConfigurationService.instance.updateRestaurant(
        ConfigurationService.instance.restaurant.copyWith(name: 'Local Site'),
      );
      await ConfigurationService.instance.updatePrinters(
        ConfigurationService.instance.printers.copyWith(
          defaultReceiptPrinterId: 'site-printer',
        ),
      );

      final brand = ConfigurationSnapshot.defaults(version: 50).copyWith(
        brandConfigurationVersion: 50,
        restaurant:
            RestaurantConfiguration.defaults().copyWith(name: 'Brand Name'),
        branding: BrandingConfiguration.defaults().copyWith(
          primaryBrandColor: '#00AA00',
        ),
        printers: PrinterPreferences.defaults().copyWith(
          defaultReceiptPrinterId: 'cloud-printer',
        ),
      );

      await ConfigurationService.instance.applyBrandFromCloud(brand);
      expect(ConfigurationService.instance.restaurant.name, 'Local Site');
      expect(
        ConfigurationService.instance.printers.defaultReceiptPrinterId,
        'site-printer',
      );
      expect(ConfigurationService.instance.branding.primaryBrandColor, '#00AA00');
    });

    test('applyBrandFromCloud is no-op when flag off', () async {
      final beforeName = ConfigurationService.instance.restaurant.name;
      final brand = ConfigurationSnapshot.defaults().copyWith(
        branding: BrandingConfiguration.defaults().copyWith(
          primaryBrandColor: '#DEADBE',
        ),
      );
      await ConfigurationService.instance.applyBrandFromCloud(brand);
      expect(ConfigurationService.instance.restaurant.name, beforeName);
      expect(
        ConfigurationService.instance.branding.primaryBrandColor,
        isNot('#DEADBE'),
      );
    });
  });

  group('Cloud backup location scoping', () {
    late MemoryCloudBackupClient client;

    setUpAll(configureTestDatabase);

    setUp(() async {
      await resetTestDatabase();
      client = MemoryCloudBackupClient();
      final service =
          OrderService.local(enablePolling: false, resetOnStart: true);
      await service.initialized;
      service.dispose();
      ConfigurationService.resetInstanceForTesting();
      await ConfigurationService.instance.initialize(isOwner: true);

      final backup = CloudBackupService.instance;
      backup.useClient(client);
      await backup.start(isMaster: true);
      await ConfigurationService.instance.updateFeatures(
        ConfigurationService.instance.features
            .withFlag('cloudBackup', true)
            .withFlag('multiLocation', true),
      );
      await backup.flushOnce();
    });

    tearDown(() async {
      await CloudBackupService.instance.flushOnce();
      await CloudBackupService.instance.resetForTesting();
      ConfigurationService.resetInstanceForTesting();
    });

    test('outbox id is location-scoped', () async {
      await ConfigurationService.instance.bindLocation('loc_bandra');
      // Drain fire-and-forget enqueue from bindLocation before asserting.
      await CloudBackupService.instance.flushOnce();

      final snap = ConfigurationService.instance.snapshot;
      client.failNext(message: 'hold-for-outbox-assert');
      await CloudBackupService.instance.enqueueConfiguration(snap);
      await CloudBackupService.instance.flushOnce();

      final pending = await CloudBackupOutboxRepository().fetchPending();
      final configRows =
          pending.where((r) => r.kind == CloudBackupKind.configuration);
      expect(
        configRows.any(
          (r) =>
              r.id == 'config-loc_bandra-v${snap.configurationVersion}',
        ),
        isTrue,
      );
    });

    test('restore rejects mismatched location', () async {
      final current = ConfigurationService.instance.configurationVersion;
      await ConfigurationService.instance.bindLocation('loc_bandra');
      await CloudBackupService.instance.flushOnce();
      client.configuration = CloudConfigEnvelope(
        deviceId: 'cloud',
        locationId: 'loc_other',
        snapshot: ConfigurationSnapshot.defaults(version: current + 20)
            .copyWith(
          locationId: 'loc_other',
          restaurant: RestaurantConfiguration.defaults()
              .copyWith(name: 'Wrong Site'),
        ),
        uploadedAt: DateTime.now(),
      );
      final applied =
          await CloudBackupService.instance.restoreConfigurationIfNewer();
      expect(applied, isFalse);
      expect(
        ConfigurationService.instance.restaurant.name,
        isNot('Wrong Site'),
      );
    });
  });
}
