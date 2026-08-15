import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/studio/component_registry.dart';
import 'package:restaurant_pos/studio/dashboard_canvas_controller.dart';
import 'package:restaurant_pos/studio/dashboard_grid_math.dart';
import 'package:restaurant_pos/studio/dashboard_palette_query.dart';
import 'package:restaurant_pos/studio/studio_section.dart';

void main() {
  group('DashboardGridMath', () {
    test('clamp keeps block inside 12-column grid', () {
      final clamped = DashboardGridMath.clamp(
        const DashboardComponentLayout(
          componentId: 'dashboard.revenue',
          x: 10,
          y: -2,
          width: 6,
          height: 0,
        ),
      );
      expect(clamped.x, 6);
      expect(clamped.y, 0);
      expect(clamped.width, 6);
      expect(clamped.height, 1);
    });

    test('findOpenSlot avoids overlap with defaults', () {
      final defaults = DashboardConfiguration.defaults();
      final slot = DashboardGridMath.findOpenSlot(
        layout: defaults.layout,
        width: 4,
        height: 2,
      );
      expect(slot.x, greaterThanOrEqualTo(0));
      expect(slot.x + 4, lessThanOrEqualTo(12));
    });
  });

  group('DashboardPaletteQuery', () {
    test('dashboardCatalog is buildable subset of ComponentRegistry', () {
      final catalog = DashboardPaletteQuery.dashboardCatalog();
      expect(catalog, isNotEmpty);
      expect(
        catalog.every((c) => c.category == 'dashboard'),
        isTrue,
      );
      for (final item in catalog) {
        expect(ComponentRegistry.find(item.id), isNotNull);
      }
      expect(
        catalog.map((c) => c.id),
        contains('dashboard.sales'),
      );
    });

    test('filter matches label / id / group', () {
      final catalog = DashboardPaletteQuery.dashboardCatalog();
      final byLabel = DashboardPaletteQuery.filter(catalog, query: 'kitchen');
      expect(byLabel.map((c) => c.id), contains('dashboard.kitchen'));

      final byGroup = DashboardPaletteQuery.filter(catalog, query: 'operations');
      expect(byGroup, isNotEmpty);
      expect(byGroup.every((c) => c.groupLabel == 'Operations'), isTrue);
    });

    test('groupBySection lists Operations and Analytics for buildable IDs', () {
      final groups = DashboardPaletteQuery.searchableGroups();
      expect(groups.keys, contains('Operations'));
      expect(groups.keys, contains('Analytics'));
      expect(
        groups['Operations']!.map((c) => c.id),
        contains('dashboard.revenue'),
      );
      expect(
        groups['Analytics']!.map((c) => c.id),
        contains('dashboard.sales'),
      );
    });
  });

  group('DashboardCanvasController', () {
    test('move / resize / visibility mutate in-memory draft', () {
      final controller = DashboardCanvasController(
        DashboardConfiguration.defaults(),
      );
      // Index 1 is floor (7×4) — full-width revenue (12) cannot move on X.
      controller.select(1);
      final before = controller.selected!;
      controller.moveSelected(toX: 1, toY: 3);
      expect(controller.selected!.x, 1);
      expect(controller.selected!.y, 3);
      controller.resizeSelected(width: 5, height: 3);
      expect(controller.selected!.width, 5);
      expect(controller.selected!.height, 3);
      controller.setVisible(false);
      expect(controller.selected!.visible, isFalse);
      expect(before.componentId, controller.selected!.componentId);
      expect(controller.isDirty, isTrue);
      controller.dispose();
    });

    test('reset restores source layout', () {
      final source = DashboardConfiguration.defaults();
      final controller = DashboardCanvasController(source);
      controller.select(0);
      controller.moveSelected(toX: 3, toY: 4);
      controller.reset(source);
      expect(controller.layout.first.x, source.layout.first.x);
      expect(controller.selectedIndex, isNull);
      controller.dispose();
    });

    test('addComponent appends registry id', () {
      final controller = DashboardCanvasController(
        const DashboardConfiguration(layout: []),
      );
      expect(controller.addComponent('dashboard.floor'), isTrue);
      expect(controller.layout, hasLength(1));
      expect(controller.layout.first.componentId, 'dashboard.floor');
      expect(controller.selectedIndex, 0);
      controller.dispose();
    });

    test('duplicate prevention blocks second add of same id', () {
      final controller = DashboardCanvasController(
        DashboardConfiguration.defaults(),
      );
      expect(controller.containsComponent('dashboard.revenue'), isTrue);
      expect(controller.canAdd('dashboard.revenue'), isFalse);
      expect(controller.addComponent('dashboard.revenue'), isFalse);
      expect(
        controller.layout.where((c) => c.componentId == 'dashboard.revenue'),
        hasLength(1),
      );
      controller.dispose();
    });

    test('removeById returns component to palette availability', () {
      final controller = DashboardCanvasController(
        DashboardConfiguration.defaults(),
      );
      expect(controller.removeById('dashboard.floor'), isTrue);
      expect(controller.containsComponent('dashboard.floor'), isFalse);
      expect(controller.canAdd('dashboard.floor'), isTrue);
      expect(controller.addComponent('dashboard.floor'), isTrue);
      controller.dispose();
    });

    test('title override mutates in-memory draft', () {
      final controller = DashboardCanvasController(
        DashboardConfiguration.defaults(),
      );
      controller.selectById('dashboard.floor');
      controller.setTitleOverride('  Custom Floor  ');
      expect(controller.selected!.titleOverride, 'Custom Floor');
      controller.setTitleOverride('   ');
      expect(controller.selected!.titleOverride, isNull);
      controller.dispose();
    });

    test('resetSelectedLayout restores baseline geometry without title', () {
      final source = DashboardConfiguration.defaults();
      final controller = DashboardCanvasController(source);
      controller.selectById('dashboard.kitchen');
      final baseline = source.layout
          .firstWhere((c) => c.componentId == 'dashboard.kitchen');
      controller.moveSelected(toX: 1, toY: 8);
      controller.resizeSelected(width: 3, height: 1);
      controller.setVisible(false);
      controller.setTitleOverride('Temp Kitchen');
      controller.resetSelectedLayout();
      final selected = controller.selected!;
      expect(selected.x, baseline.x);
      expect(selected.y, baseline.y);
      expect(selected.width, baseline.width);
      expect(selected.height, baseline.height);
      expect(selected.visible, baseline.visible);
      expect(selected.titleOverride, isNull);
      controller.dispose();
    });

    test('isDirty tracks draft vs baseline across remount-style init', () {
      final baseline = DashboardConfiguration.defaults();
      final dirtyDraft = baseline.copyWith(
        layout: [
          baseline.layout.first.copyWith(width: 6),
          ...baseline.layout.skip(1),
        ],
      );
      final controller = DashboardCanvasController(
        baseline,
        draft: dirtyDraft,
      );
      expect(controller.isDirty, isTrue);
      expect(controller.source, baseline);
      controller.reset(baseline);
      expect(controller.isDirty, isFalse);
      expect(controller.draft, baseline);
      controller.dispose();
    });
  });

  group('StudioSection', () {
    test('dashboardBuilder is active (not coming soon)', () {
      expect(StudioSection.dashboardBuilder.isComingSoon, isFalse);
      expect(
        StudioSectionX.activeSections,
        contains(StudioSection.dashboardBuilder),
      );
      expect(
        StudioSectionX.comingSoonSections,
        isNot(contains(StudioSection.dashboardBuilder)),
      );
    });
  });
}
