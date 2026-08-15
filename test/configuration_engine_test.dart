import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/models/configuration/configuration_snapshot.dart';
import 'package:restaurant_pos/services/configuration/configuration_service.dart';
import 'package:restaurant_pos/services/database/configuration_repository.dart';
import 'package:restaurant_pos/services/database/database_service.dart';
import 'package:restaurant_pos/services/network/websocket_service.dart';
import 'package:restaurant_pos/services/order_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/test_database.dart';

void main() {
  setUpAll(configureTestDatabase);

  setUp(() async {
    await resetTestDatabase();
  });

  Future<void> bootLocalDb() async {
    final service =
        OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;
    service.dispose();
  }

  group('Schema migration v2 → v3', () {
    test('onUpgrade creates configuration tables without wipe', () async {
      final dir = await Directory.systemTemp.createTemp('labkot_cfg_');
      final path = p.join(dir.path, 'migrate.db');
      addTearDown(() async {
        await dir.delete(recursive: true);
      });

      final v2 = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: (db, version) async {
            await DatabaseService.createV1OperationalSchema(db);
            await DatabaseService.createV2SalesLedgerSchema(db);
          },
        ),
      );
      await v2.insert('orders', {
        'order_id': 'keep-me',
        'table_number': 1,
        'notes': null,
        'order_status': 'newOrder',
        'created_at': 1,
        'ready_at': null,
        'dining_started_at': null,
        'bill_requested_at': null,
        'updated_at': 1,
      });
      await v2.close();

      final v3 = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 3,
          onUpgrade: (db, oldVersion, newVersion) async {
            if (oldVersion < 3) {
              await DatabaseService.createV3ConfigurationSchema(db);
            }
          },
        ),
      );

      final tables = await v3.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table'",
      );
      final names = tables.map((r) => r['name'] as String).toSet();
      expect(names.contains('configuration_meta'), isTrue);
      expect(names.contains('configuration_sections'), isTrue);
      expect(names.contains('sales'), isTrue);

      final orders = await v3.query('orders');
      expect(orders.first['order_id'], 'keep-me');
      await v3.close();
    });
  });

  group('ConfigurationRepository', () {
    late ConfigurationRepository repo;

    setUp(() async {
      await bootLocalDb();
      repo = ConfigurationRepository();
    });

    test('ensureDefaults seeds version 1 snapshot', () async {
      await repo.ensureDefaults();
      final snap = await repo.loadSnapshot();
      expect(snap.configurationVersion, 1);
      expect(snap.restaurant.name, isNotEmpty);
      expect(snap.features.isEnabled('salesModule'), isTrue);
      expect(snap.entities.label('table'), 'Table');
    });

    test('saveSection bumps configuration version', () async {
      await repo.ensureDefaults();
      final before = await repo.readVersion();
      await repo.saveSection(
        sectionKey: ConfigurationSectionKey.restaurant,
        payload: RestaurantConfiguration.defaults()
            .copyWith(name: 'Cafe Atlas')
            .toJson(),
      );
      final after = await repo.readVersion();
      expect(after, before + 1);
      final snap = await repo.loadSnapshot();
      expect(snap.restaurant.name, 'Cafe Atlas');
    });

    test('loadSnapshot uses defaults for a corrupt section', () async {
      await repo.ensureDefaults();
      final db = await DatabaseService.instance.database;
      await db.update(
        'configuration_sections',
        {'payload_json': '{not-json'},
        where: 'section_key = ?',
        whereArgs: [ConfigurationSectionKey.restaurant],
      );
      final snap = await repo.loadSnapshot();
      expect(snap.restaurant.name, RestaurantConfiguration.defaults().name);
      expect(snap.restaurant.taxPercent, 5.0);
      expect(snap.branding, isNotNull);
    });
  });

  group('ConfigurationService', () {
    setUp(() async {
      await bootLocalDb();
      await ConfigurationService.instance.initialize(isOwner: true);
    });

    test('caches snapshot and reloads only after mutation', () async {
      final service = ConfigurationService.instance;
      final v1 = service.configurationVersion;
      expect(service.snapshot.restaurant.name, isNotEmpty);

      await service.updateRestaurant(
        service.restaurant.copyWith(name: 'Harbor Kitchen'),
      );
      expect(service.configurationVersion, v1 + 1);
      expect(service.restaurant.name, 'Harbor Kitchen');
    });

    test('applyRemoteIfNewer respects version', () async {
      final service = ConfigurationService.instance;
      final current = service.configurationVersion;
      final older = ConfigurationSnapshot.defaults(version: current);
      expect(await service.applyRemoteIfNewer(older), isFalse);

      final newer = ConfigurationSnapshot.defaults(version: current + 5)
          .copyWith(
        restaurant: RestaurantConfiguration.defaults()
            .copyWith(name: 'Remote Name'),
      );
      expect(await service.applyRemoteIfNewer(newer), isTrue);
      expect(service.restaurant.name, 'Remote Name');
      expect(service.configurationVersion, current + 5);
    });

    test('feature flags and entity labels are readable', () {
      final service = ConfigurationService.instance;
      expect(service.features.isEnabled('splitBills'), isFalse);
      expect(service.entities.label('waiter'), 'Waiter');
      expect(service.dashboard.layout, isNotEmpty);
      expect(service.receipt.showGst, isTrue);
      expect(service.waiter.gridColumns, greaterThan(0));
      expect(service.counter.defaultPage, isNotEmpty);
      expect(service.printers.printers, isEmpty);
    });

    test('client cannot write configuration', () async {
      ConfigurationService.resetInstanceForTesting();
      await ConfigurationService.instance.initialize(isOwner: false);
      expect(
        () => ConfigurationService.instance.updateRestaurant(
          RestaurantConfiguration.defaults(),
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('client applyRemoteIfNewer persists cache across restart', () async {
      ConfigurationService.resetInstanceForTesting();
      await ConfigurationService.instance.initialize(isOwner: false);
      final remote = ConfigurationSnapshot.defaults(version: 12).copyWith(
        restaurant: RestaurantConfiguration.defaults().copyWith(
          name: 'Cached Cafe',
          taxPercent: 18,
        ),
      );
      expect(
        await ConfigurationService.instance.applyRemoteIfNewer(remote),
        isTrue,
      );

      ConfigurationService.resetInstanceForTesting();
      await ConfigurationService.instance.initialize(isOwner: false);
      expect(ConfigurationService.instance.restaurant.name, 'Cached Cafe');
      expect(ConfigurationService.instance.restaurant.taxPercent, 18);
      expect(ConfigurationService.instance.configurationVersion, 12);
    });

    test('updateDashboard persists layout and bumps version', () async {
      final service = ConfigurationService.instance;
      final before = service.configurationVersion;
      final next = DashboardConfiguration.defaults().copyWith(
        layout: [
          const DashboardComponentLayout(
            componentId: 'dashboard.revenue',
            x: 0,
            y: 0,
            width: 12,
            height: 3,
            visible: true,
            titleOverride: 'Studio Revenue',
          ),
        ],
      );
      final saved = await service.updateDashboard(next);
      expect(saved.configurationVersion, before + 1);
      expect(service.dashboard.layout, hasLength(1));
      expect(service.dashboard.layout.first.height, 3);
      expect(service.dashboard.layout.first.titleOverride, 'Studio Revenue');

      final reloaded = await ConfigurationRepository().loadSnapshot();
      expect(reloaded.configurationVersion, before + 1);
      expect(reloaded.dashboard.layout.first.titleOverride, 'Studio Revenue');
    });

    test('commitSnapshot persists dashboard section with version bump', () async {
      final service = ConfigurationService.instance;
      final before = service.configurationVersion;
      final draft = service.snapshot.copyWith(
        dashboard: service.dashboard.copyWith(
          layout: [
            ...service.dashboard.layout,
            const DashboardComponentLayout(
              componentId: 'dashboard.sales',
              x: 0,
              y: 12,
              width: 4,
              height: 2,
            ),
          ],
        ),
      );
      final saved = await service.commitSnapshot(draft);
      expect(saved.configurationVersion, before + 1);
      expect(
        saved.dashboard.layout.any((c) => c.componentId == 'dashboard.sales'),
        isTrue,
      );
    });
  });

  group('Configuration snapshot JSON', () {
    test('round-trips all sections', () {
      final original = ConfigurationSnapshot.defaults(version: 9).copyWith(
        restaurant:
            RestaurantConfiguration.defaults().copyWith(gstNumber: '27ABCDE'),
        branding: BrandingConfiguration.defaults()
            .copyWith(primaryBrandColor: '#112233'),
        workflow: const WorkflowConfiguration(
          nodes: [
            WorkflowNode(id: 'n1', componentId: 'workflow.start'),
            WorkflowNode(id: 'n2', componentId: 'workflow.end'),
          ],
          edges: [
            WorkflowEdge(id: 'e1', fromNodeId: 'n1', toNodeId: 'n2'),
          ],
        ),
      );
      final restored = ConfigurationSnapshot.fromJson(original.toJson());
      expect(restored.configurationVersion, 9);
      expect(restored.restaurant.gstNumber, '27ABCDE');
      expect(restored.branding.primaryBrandColor, '#112233');
      expect(restored.features.flags.containsKey('tips'), isTrue);
      expect(restored.workflow, original.workflow);
      expect(restored.workflow.nodes.first.componentId, 'workflow.start');
      expect(restored.printers, original.printers);
    });
  });

  group('ConfigurationService.updateWorkflow', () {
    test('persists typed graph and bumps version', () async {
      final boot =
          OrderService.local(enablePolling: false, resetOnStart: true);
      await boot.initialized;
      boot.dispose();
      await ConfigurationService.instance.initialize(isOwner: true);

      final service = ConfigurationService.instance;
      final before = service.configurationVersion;
      final next = const WorkflowConfiguration(
        nodes: [
          WorkflowNode(
            id: 's1',
            componentId: 'workflow.notify',
            props: {'message': 'saved'},
          ),
        ],
        edges: [],
      );
      final saved = await service.updateWorkflow(next);
      expect(saved.configurationVersion, before + 1);
      expect(saved.workflow, next);
    });
  });

  group('WebSocket event constants', () {
    test('configuration_updated event name is stable', () {
      expect(
        WebSocketService.configurationUpdatedEvent,
        'configuration_updated',
      );
      expect(WebSocketService.stateUpdatedEvent, 'state_updated');
    });
  });
}
