import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/models/configuration/configuration_snapshot.dart';
import 'package:restaurant_pos/models/table_status.dart';
import 'package:restaurant_pos/runtime/runtime.dart';
import 'package:restaurant_pos/services/configuration/configuration_service.dart';
import 'package:restaurant_pos/services/database/configuration_repository.dart';
import 'package:restaurant_pos/services/order_service.dart';
import 'package:restaurant_pos/studio/dashboard_canvas_controller.dart';
import 'package:restaurant_pos/studio/dashboard_palette_query.dart';
import 'package:restaurant_pos/utils/operations_snapshot.dart';
import 'package:restaurant_pos/widgets/counter/dashboard/dashboard_panel.dart';
import 'package:restaurant_pos/widgets/counter/dashboard/table_status_panel.dart';

import 'support/test_database.dart';

OperationsSnapshot _ops() {
  return OperationsSnapshot(
    now: DateTime(2026, 8, 3),
    totalTables: 12,
    activeTables: 2,
    statusCounts: {for (final s in TableStatus.values) s: 0},
    activeOrders: 1,
    kitchenNew: 0,
    kitchenPreparing: 1,
    kitchenReady: 0,
    pendingBills: 1,
    pendingAmount: 500,
    oldestBillingTable: null,
    longestKitchenWait: const Duration(minutes: 3),
    attentionItems: const [],
    systemOnline: true,
    connectedDevices: 1,
  );
}

RenderContext _ctx(ConfigurationSnapshot snapshot) {
  return RenderContext(
    snapshot: snapshot,
    screenSize: const Size(1280, 800),
    platform: TargetPlatform.macOS,
    extra: {'operations': _ops()},
  );
}

void main() {
  setUpAll(configureTestDatabase);

  setUp(() async {
    await resetTestDatabase();
    RuntimeBootstrap.resetForTesting();
  });

  Future<void> bootOwnerConfig() async {
    final service =
        OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;
    service.dispose();
    await ConfigurationService.instance.initialize(isOwner: true);
  }

  group('Step 6B.1.7 acceptance — palette / dirty / reset', () {
    test('palette offers only Runtime-buildable dashboard IDs', () {
      final catalog = DashboardPaletteQuery.dashboardCatalog();
      final ids = catalog.map((c) => c.id).toSet();
      expect(
        ids,
        containsAll({
          'dashboard.revenue',
          'dashboard.floor',
          'dashboard.kitchen',
          'dashboard.pendingBills',
          'dashboard.sales',
          'dashboard.avgBill',
          'dashboard.transactions',
          'dashboard.paymentMethods',
          'dashboard.activeTables',
        }),
      );
      final engine = RuntimeBootstrap.ensureInitialized();
      for (final id in ids) {
        expect(engine.renderer.factory.canCreate(id), isTrue);
      }
    });

    test('resetSelectedLayout restores saved baseline titleOverride', () {
      final defaults = DashboardConfiguration.defaults();
      final baseline = defaults.copyWith(
        layout: [
          for (final item in defaults.layout)
            if (item.componentId == 'dashboard.floor')
              item.copyWith(titleOverride: 'Saved Floor')
            else
              item,
        ],
      );
      final floor = baseline.layout
          .firstWhere((c) => c.componentId == 'dashboard.floor');
      final controller = DashboardCanvasController(baseline);
      controller.selectById('dashboard.floor');
      controller.setTitleOverride('Temporary');
      controller.moveSelected(toX: 2, toY: 9);
      controller.resetSelectedLayout();
      expect(controller.selected!.titleOverride, 'Saved Floor');
      expect(controller.selected!.x, floor.x);
      expect(controller.selected!.y, floor.y);
      controller.dispose();
    });

    test('canvas Reset clears isDirty back to source', () {
      final source = DashboardConfiguration.defaults();
      final controller = DashboardCanvasController(source);
      expect(controller.isDirty, isFalse);
      expect(controller.source, source);
      controller.select(1);
      controller.moveSelected(toX: 1, toY: 4);
      expect(controller.isDirty, isTrue);
      controller.reset(source);
      expect(controller.isDirty, isFalse);
      expect(controller.draft, source);
      controller.dispose();
    });
  });

  group('Step 6B.1.7 acceptance — save → load → runtime', () {
    test('updateDashboard survives reload and Runtime parse', () async {
      await bootOwnerConfig();
      final service = ConfigurationService.instance;
      final before = service.configurationVersion;

      final edited = DashboardConfiguration(
        version: service.dashboard.version,
        layout: [
          const DashboardComponentLayout(
            componentId: 'dashboard.revenue',
            x: 0,
            y: 0,
            width: 12,
            height: 2,
            titleOverride: 'Shift KPIs',
          ),
          const DashboardComponentLayout(
            componentId: 'dashboard.floor',
            x: 0,
            y: 2,
            width: 7,
            height: 4,
            titleOverride: 'Main Floor',
          ),
          const DashboardComponentLayout(
            componentId: 'dashboard.kitchen',
            x: 7,
            y: 2,
            width: 5,
            height: 4,
          ),
        ],
        metadata: const {'studio': '6B.1.7'},
      );

      final saved = await service.updateDashboard(edited);
      expect(saved.configurationVersion, before + 1);

      final reloaded = await ConfigurationRepository().loadSnapshot();
      expect(reloaded.configurationVersion, before + 1);
      expect(reloaded.dashboard.layout, hasLength(3));
      expect(
        reloaded.dashboard.layout
            .firstWhere((c) => c.componentId == 'dashboard.floor')
            .titleOverride,
        'Main Floor',
      );
      expect(reloaded.dashboard.metadata['studio'], '6B.1.7');

      final roundTrip = DashboardConfiguration.fromJson(
        reloaded.dashboard.toJson(),
      );
      expect(roundTrip, reloaded.dashboard);

      final engine = RuntimeBootstrap.ensureInitialized();
      final parsed = engine.dashboard.parse(roundTrip);
      expect(parsed, hasLength(3));
      expect(
        parsed
            .firstWhere((c) => c.id == 'dashboard.floor')
            .props['titleOverride'],
        'Main Floor',
      );
      expect(
        parsed
            .firstWhere((c) => c.id == 'dashboard.revenue')
            .props['titleOverride'],
        'Shift KPIs',
      );
    });

    testWidgets('saved titleOverride renders in Runtime widgets',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final engine = RuntimeBootstrap.ensureInitialized();
      final config = const DashboardConfiguration(
        layout: [
          DashboardComponentLayout(
            componentId: 'dashboard.revenue',
            x: 0,
            y: 0,
            width: 12,
            height: 2,
            titleOverride: 'Shift KPIs',
          ),
          DashboardComponentLayout(
            componentId: 'dashboard.floor',
            x: 0,
            y: 2,
            width: 12,
            height: 4,
            titleOverride: 'Main Floor',
          ),
        ],
      );
      final snapshot = ConfigurationSnapshot.defaults().copyWith(
        dashboard: config,
      );
      final body = engine.dashboard.buildBody(_ctx(snapshot), config);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: body),
          ),
        ),
      );

      expect(find.text('Shift KPIs'), findsOneWidget);
      expect(find.text('Main Floor'), findsOneWidget);
      expect(find.byType(DashboardPanel), findsWidgets);
      expect(find.byType(TableStatusPanel), findsOneWidget);
    });

    test('commitSnapshot bumps version and invalidates Runtime cache',
        () async {
      await bootOwnerConfig();
      final service = ConfigurationService.instance;
      final before = service.configurationVersion;
      final engine = RuntimeBootstrap.ensureInitialized();

      final draft = service.snapshot.copyWith(
        dashboard: service.dashboard.copyWith(
          layout: [
            service.dashboard.layout.first.copyWith(
              titleOverride: 'Studio Saved Title',
            ),
            ...service.dashboard.layout.skip(1),
          ],
        ),
      );

      final saved = await service.commitSnapshot(draft);
      expect(saved.configurationVersion, before + 1);

      final defs = engine.dashboard.resolve(
        _ctx(saved),
        saved.dashboard,
      );
      expect(defs.first.props['titleOverride'], 'Studio Saved Title');
    });

    test('same configurationVersion fingerprint busts on title change', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      final snapshot = ConfigurationSnapshot.defaults(version: 3);
      final base = DashboardConfiguration.defaults();
      final withTitleA = base.copyWith(
        layout: [
          base.layout.first.copyWith(titleOverride: 'A'),
          ...base.layout.skip(1),
        ],
      );
      final withTitleB = base.copyWith(
        layout: [
          base.layout.first.copyWith(titleOverride: 'B'),
          ...base.layout.skip(1),
        ],
      );
      final a = engine.dashboard.resolve(_ctx(snapshot), withTitleA);
      final b = engine.dashboard.resolve(_ctx(snapshot), withTitleB);
      expect(a.first.props['titleOverride'], 'A');
      expect(b.first.props['titleOverride'], 'B');
      expect(identical(a, b), isFalse);
    });

    test('legacy widgets JSON still migrates after 6B.1 changes', () {
      final migrated = DashboardConfiguration.fromJson({
        'widgets': [
          {'id': 'kpi_row', 'visible': true, 'order': 0, 'size': 'full'},
          {'id': 'floor_status', 'visible': true, 'order': 1, 'size': 'large'},
        ],
      });
      expect(migrated.layout.map((c) => c.componentId), [
        'dashboard.revenue',
        'dashboard.floor',
      ]);
      final engine = RuntimeBootstrap.ensureInitialized();
      final parsed = engine.dashboard.parse(migrated);
      expect(parsed.map((c) => c.id), [
        'dashboard.revenue',
        'dashboard.floor',
      ]);
    });
  });
}
