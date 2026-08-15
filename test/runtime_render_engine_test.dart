import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/billing/payment_method.dart';
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/models/configuration/configuration_snapshot.dart';
import 'package:restaurant_pos/models/counter/counter_nav_destination.dart';
import 'package:restaurant_pos/models/order_item.dart';
import 'package:restaurant_pos/models/order_model.dart';
import 'package:restaurant_pos/models/order_status.dart';
import 'package:restaurant_pos/models/restaurant_table.dart';
import 'package:restaurant_pos/models/table_status.dart';
import 'package:restaurant_pos/runtime/runtime.dart';
import 'package:restaurant_pos/studio/component_registry.dart';
import 'package:restaurant_pos/utils/operations_snapshot.dart';
import 'package:restaurant_pos/widgets/counter/dashboard/dashboard_kpi_row.dart';

OperationsSnapshot _emptyOps() {
  return OperationsSnapshot(
    now: DateTime(2026, 1, 1),
    totalTables: 12,
    activeTables: 0,
    statusCounts: {for (final s in TableStatus.values) s: 0},
    activeOrders: 0,
    kitchenNew: 0,
    kitchenPreparing: 0,
    kitchenReady: 0,
    pendingBills: 0,
    pendingAmount: 0,
    oldestBillingTable: null,
    longestKitchenWait: null,
    attentionItems: const [],
    systemOnline: true,
    connectedDevices: 0,
  );
}

RenderContext _ctx(
  ConfigurationSnapshot snapshot, {
  Map<String, Object?> extra = const {},
}) {
  return RenderContext(
    snapshot: snapshot,
    screenSize: const Size(1280, 800),
    platform: TargetPlatform.macOS,
    extra: {
      'operations': _emptyOps(),
      ...extra,
    },
  );
}

void main() {
  setUp(() {
    RuntimeBootstrap.resetForTesting();
  });

  group('ComponentIdResolver / registry lookup', () {
    test('canonicalizes legacy dashboard ids to ComponentRegistry ids', () {
      expect(
        ComponentIdResolver.canonicalize('kpi_row'),
        'dashboard.revenue',
      );
      expect(
        ComponentIdResolver.canonicalize('floor_status'),
        'dashboard.floor',
      );
      expect(ComponentIdResolver.canonicalize('logo'), 'receipt.logo');
      expect(ComponentIdResolver.canonicalize('gst'), 'receipt.tax');
      expect(
        ComponentRegistry.find(
          ComponentIdResolver.canonicalize('pending_bills'),
        ),
        isNotNull,
      );
    });
  });

  group('Registry consistency', () {
    test('every registered builder has a ComponentRegistry entry', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      for (final id in engine.registry.registeredIds) {
        expect(
          ComponentRegistry.find(id),
          isNotNull,
          reason: 'Missing catalog entry for builder $id',
        );
      }
    });

    test('no duplicate builder IDs after bootstrap', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      final ids = engine.registry.registeredIds.toList();
      expect(ids.toSet().length, ids.length);
    });
  });

  group('RendererFactory / RenderRegistry', () {
    test('factory resolves registered builders without switch statements', () {
      final registry = RenderRegistry();
      var hits = 0;
      registry.register('dashboard.revenue', (context, component) {
        hits++;
        return Text(component.id);
      });
      final factory = RendererFactory(registry);
      final snapshot = ConfigurationSnapshot.defaults();
      final widget = factory.create(
        _ctx(snapshot),
        const RenderComponent(id: 'kpi_row'),
      );
      expect(widget, isA<Text>());
      expect(hits, 1);
      expect(factory.canCreate('dashboard.revenue'), isTrue);
      expect(factory.canCreate('unknown.widget'), isFalse);
    });
  });

  group('Feature visibility', () {
    test('hides counter.reports when reportsModule is disabled', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      final snapshot = ConfigurationSnapshot.defaults().copyWith(
        features: FeatureConfiguration.defaults().withFlag(
          'reportsModule',
          false,
        ),
      );
      final defs = engine.renderer.resolveDefinitions(
        surface: 'counter',
        context: _ctx(snapshot),
        components: engine.counter.parse(snapshot.counter),
      );
      expect(defs.any((c) => c.id == 'counter.reports'), isFalse);
      expect(defs.any((c) => c.id == 'counter.sales'), isTrue);
    });

    test('CounterNavDestination hides sales/reports by feature flags', () {
      final features = FeatureConfiguration.defaults()
          .withFlag('salesModule', false)
          .withFlag('reportsModule', false);
      final visible = CounterNavDestinationX.visibleFor(features);
      expect(visible.contains(CounterNavDestination.sales), isFalse);
      expect(visible.contains(CounterNavDestination.reports), isFalse);
      expect(visible.contains(CounterNavDestination.billing), isTrue);
      expect(visible.contains(CounterNavDestination.dashboard), isTrue);
    });

    test('respects explicit featureKey on RenderComponent', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      final snapshot = ConfigurationSnapshot.defaults().copyWith(
        features: FeatureConfiguration.defaults().withFlag(
          'salesModule',
          false,
        ),
      );
      final defs = engine.renderer.resolveDefinitions(
        surface: 'test',
        context: _ctx(snapshot),
        components: const [
          RenderComponent(
            id: 'custom.salesCard',
            featureKey: 'salesModule',
          ),
        ],
      );
      expect(defs, isEmpty);
    });
  });

  group('Terminology', () {
    test('RenderContext.entity resolves Table → Cabana', () {
      final snapshot = ConfigurationSnapshot.defaults().copyWith(
        entities: EntityConfiguration.defaults().withLabel('table', 'Cabana'),
      );
      final context = _ctx(snapshot);
      expect(context.entity('table'), 'Cabana');
      expect(context.label('waiter'), 'Waiter');
    });

    test('kpi builder receives Cabana table terminology', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      final snapshot = ConfigurationSnapshot.defaults().copyWith(
        entities: EntityConfiguration.defaults().withLabel('table', 'Cabana'),
      );
      final widget = engine.renderer.factory.create(
        _ctx(snapshot),
        const RenderComponent(id: 'dashboard.revenue'),
      );
      expect(widget, isA<DashboardKpiRow>());
      expect((widget! as DashboardKpiRow).tableLabel, 'Cabana');
    });
  });

  group('Layout metadata', () {
    test('parses order and visibility from typed layout; sorts by y then x', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      final snapshot = ConfigurationSnapshot.defaults();
      final defs = engine.dashboard.resolve(
        _ctx(snapshot),
        const DashboardConfiguration(
          layout: [
            DashboardComponentLayout(
              componentId: 'dashboard.pendingBills',
              x: 0,
              y: 5,
              width: 6,
              height: 2,
              visible: true,
            ),
            DashboardComponentLayout(
              componentId: 'dashboard.revenue',
              x: 0,
              y: 1,
              width: 12,
              height: 2,
              visible: true,
            ),
            DashboardComponentLayout(
              componentId: 'dashboard.kitchen',
              x: 0,
              y: 0,
              width: 5,
              height: 2,
              visible: false,
            ),
          ],
        ),
      );
      expect(defs.map((c) => c.id).toList(), [
        'dashboard.revenue',
        'dashboard.pendingBills',
      ]);
      expect(defs.first.order, 1000 + 0); // y*1000 + x
      expect(defs.last.order, 5000);
    });

    test('forwards titleOverride into render props for Studio preview', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      final components = engine.dashboard.parse(
        const DashboardConfiguration(
          layout: [
            DashboardComponentLayout(
              componentId: 'dashboard.floor',
              x: 0,
              y: 0,
              width: 7,
              height: 4,
              titleOverride: 'Main Floor',
            ),
          ],
        ),
      );
      expect(components, hasLength(1));
      expect(components.first.props['titleOverride'], 'Main Floor');
    });
  });

  group('Render cache', () {
    test('caches resolved definitions; invalidates on version change', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      final v1 = ConfigurationSnapshot.defaults(version: 1);
      final components = engine.dashboard.parse(v1.dashboard);

      final a = engine.renderer.resolveDefinitions(
        surface: 'dashboard',
        context: _ctx(v1),
        components: components,
      );
      final b = engine.renderer.resolveDefinitions(
        surface: 'dashboard',
        context: _ctx(v1),
        components: components,
      );
      expect(identical(a, b), isTrue);
      expect(engine.renderer.cacheSize, 1);

      RuntimeBootstrap.onConfigurationChanged(configurationVersion: 2);
      expect(engine.renderer.cacheSize, 0);

      final v2 = v1.copyWith(configurationVersion: 2);
      final c = engine.renderer.resolveDefinitions(
        surface: 'dashboard',
        context: _ctx(v2),
        components: components,
      );
      expect(identical(a, c), isFalse);
      expect(c, hasLength(a.length));
    });
  });

  group('Dashboard + Receipt runtimes', () {
    test('dashboard runtime resolves ordered widgets from defaults', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      final snapshot = ConfigurationSnapshot.defaults();
      final defs = engine.dashboard.resolve(_ctx(snapshot), snapshot.dashboard);
      expect(defs.length, snapshot.dashboard.layout.length);
      expect(defs.every((c) => c.props.containsKey('gridX')), isTrue);
      expect(defs.every((c) => c.width == null), isTrue);
    });

    test('dashboard skips unknown component IDs gracefully', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      final snapshot = ConfigurationSnapshot.defaults();
      final defs = engine.dashboard.resolve(
        _ctx(snapshot),
        const DashboardConfiguration(
          layout: [
            DashboardComponentLayout(
              componentId: 'dashboard.revenue',
              x: 0,
              y: 0,
              width: 12,
              height: 2,
            ),
            DashboardComponentLayout(
              componentId: 'dashboard.doesNotExist',
              x: 0,
              y: 1,
              width: 6,
              height: 2,
            ),
          ],
        ),
      );
      expect(defs.map((c) => c.id).toList(), ['dashboard.revenue']);
    });

    test('dashboard buildBody lays out from configuration layout', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      final snapshot = ConfigurationSnapshot.defaults();
      final body = engine.dashboard.buildBody(
        _ctx(snapshot),
        snapshot.dashboard,
      );
      expect(body, isA<Column>());
    });

    test('receipt runtime respects show* flags and section order', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      const receipt = ReceiptConfiguration(
        sections: ['logo', 'items', 'gst', 'footer', 'qr'],
        showLogo: true,
        showAddress: true,
        showGst: false,
        showQr: false,
        showFooter: true,
      );
      final snapshot = ConfigurationSnapshot.defaults().copyWith(
        receipt: receipt,
      );
      final defs = engine.receipt.resolve(_ctx(snapshot), receipt);
      expect(defs.map((c) => c.id).toList(), [
        'receipt.logo',
        'receipt.items',
        'receipt.footer',
      ]);
    });

    test('receipt text path uses terminology and config order', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      final snapshot = ConfigurationSnapshot.defaults().copyWith(
        entities: EntityConfiguration.defaults().withLabel('table', 'Cabana'),
      );
      final text = engine.receipt.buildText(
        _ctx(snapshot),
        snapshot.receipt,
        table: const RestaurantTable(
          id: 3,
          number: 3,
          seats: 4,
          status: TableStatus.billing,
        ),
        order: OrderModel(
          orderId: 'ord-1',
          tableNumber: 3,
          items: const [
            OrderItem(name: 'Tea', quantity: 1, unitPrice: 10),
          ],
          timestamp: DateTime(2026, 1, 1, 12),
          orderStatus: OrderStatus.ready,
        ),
        paymentMethod: PaymentMethod.cash,
        gstRate: 0.05,
      );
      expect(text, contains('Cabana: 3'));
      expect(text, contains('Tea'));
      expect(text, contains('GST'));
      expect(text, contains('Thank you'));
    });
  });

  group('Workflow / Waiter / Counter interfaces', () {
    test('workflow runtime parses steps without executing logic', () async {
      final engine = RuntimeBootstrap.ensureInitialized();
      final config = WorkflowConfiguration.fromJson({
        'nodes': [
          {
            'id': 's1',
            'componentId': 'workflow.notify',
            'props': {'message': 'hi'},
          },
        ],
        'edges': [],
      });
      final steps = engine.workflow.parse(config);
      expect(steps, hasLength(1));
      expect(steps.first.componentId, 'workflow.notify');
      expect(steps.first.props['message'], 'hi');
      final graph = engine.workflow.resolve(config);
      expect(graph.orderedNodeIds, ['s1']);
      await engine.workflow.execute(
        _ctx(ConfigurationSnapshot.defaults()),
        config,
      );
    });

    test('waiter runtime includes quickBill when enabled', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      final config = WaiterConfiguration.defaults();
      final components = engine.waiter.parse(config);
      expect(components.any((c) => c.id == 'waiter.quickBill'), isTrue);
      expect(components.any((c) => c.id == 'waiter.tableGrid'), isTrue);
    });

    test('RuntimeBootstrap is idempotent', () {
      final a = RuntimeBootstrap.ensureInitialized();
      final b = RuntimeBootstrap.ensureInitialized();
      expect(identical(a, b), isTrue);
    });
  });
}
