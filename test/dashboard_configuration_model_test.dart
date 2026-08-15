import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/models/configuration/configuration_snapshot.dart';
import 'package:restaurant_pos/studio/component_registry.dart';

void main() {
  group('DashboardComponentLayout', () {
    test('json round-trip and value equality', () {
      const original = DashboardComponentLayout(
        componentId: 'dashboard.revenue',
        x: 0,
        y: 0,
        width: 4,
        height: 2,
        visible: true,
        titleOverride: 'Today',
      );
      final restored = DashboardComponentLayout.fromJson(original.toJson());
      expect(restored, original);
      expect(restored.copyWith(visible: false).visible, isFalse);
      expect(
        restored.copyWith(clearTitleOverride: true).titleOverride,
        isNull,
      );
    });
  });

  group('DashboardConfiguration', () {
    test('defaults match production dashboard component set', () {
      final defaults = DashboardConfiguration.defaults();
      expect(defaults.version, 1);
      expect(defaults.metadata, isEmpty);
      expect(
        defaults.layout.map((c) => c.componentId).toList(),
        [
          'dashboard.revenue',
          'dashboard.floor',
          'dashboard.kitchen',
          'dashboard.pendingBills',
        ],
      );
      for (final component in defaults.layout) {
        expect(ComponentRegistry.find(component.componentId), isNotNull);
        expect(component.visible, isTrue);
      }
    });

    test('toJson / fromJson round-trip typed layout', () {
      final original = DashboardConfiguration.defaults().copyWith(
        metadata: const {'source': 'test'},
      );
      final restored = DashboardConfiguration.fromJson(original.toJson());
      expect(restored, original);
      expect(restored.metadata['source'], 'test');
    });

    test('migrates legacy widgets maps to typed layout', () {
      final migrated = DashboardConfiguration.fromJson({
        'widgets': [
          {
            'id': 'kpi_row',
            'type': 'kpi',
            'visible': true,
            'order': 0,
            'size': 'full',
          },
          {
            'id': 'floor_status',
            'visible': true,
            'order': 1,
            'size': 'large',
          },
          {
            'id': 'kitchen_ops',
            'visible': false,
            'order': 2,
            'size': 'medium',
          },
          {
            'id': 'pending_bills',
            'visible': true,
            'order': 3,
            'size': 'medium',
          },
        ],
      });

      expect(migrated.layout.map((c) => c.componentId).toList(), [
        'dashboard.revenue',
        'dashboard.floor',
        'dashboard.kitchen',
        'dashboard.pendingBills',
      ]);
      expect(migrated.layout[2].visible, isFalse);
      expect(migrated.layout[0].width, 12); // full
      expect(migrated.layout[1].width, 7); // large
      expect(migrated.layout[0].y, 0);
      expect(migrated.layout[3].y, 3);
    });

    test('missing dashboard section falls back to defaults', () {
      final snapshot = ConfigurationSnapshot.fromJson({
        'configurationVersion': 1,
      });
      expect(snapshot.dashboard, DashboardConfiguration.defaults());
    });

    test('empty dashboard payload falls back to defaults', () {
      expect(
        DashboardConfiguration.fromJson({}),
        DashboardConfiguration.defaults(),
      );
    });

    test('layout is the single source of truth (no widgets bridge)', () {
      final defaults = DashboardConfiguration.defaults();
      expect(defaults.layout, hasLength(4));
      expect(defaults.layout.first.componentId, 'dashboard.revenue');
      final json = defaults.toJson();
      expect(json.containsKey('layout'), isTrue);
      expect(json.containsKey('widgets'), isFalse);
    });

    test('copyWith replaces layout immutably', () {
      final original = DashboardConfiguration.defaults();
      final next = original.copyWith(
        layout: [
          original.layout.first.copyWith(visible: false),
        ],
      );
      expect(original.layout.first.visible, isTrue);
      expect(next.layout, hasLength(1));
      expect(next.layout.first.visible, isFalse);
    });
  });
}
