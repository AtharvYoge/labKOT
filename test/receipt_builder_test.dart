import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/runtime/runtime.dart';
import 'package:restaurant_pos/services/configuration/configuration_service.dart';
import 'package:restaurant_pos/services/order_service.dart';
import 'package:restaurant_pos/studio/component_registry.dart';
import 'package:restaurant_pos/studio/receipt_canvas_controller.dart';
import 'package:restaurant_pos/studio/receipt_palette_query.dart';
import 'package:restaurant_pos/studio/receipt_section_ids.dart';
import 'package:restaurant_pos/studio/receipt_templates.dart';
import 'package:restaurant_pos/studio/studio_section.dart';

import 'support/test_database.dart';

bool _showFlagMatchesSections(ReceiptConfiguration config) {
  final keys = {
    for (final s in config.sections) ReceiptSectionIds.toConfigKey(s),
  };
  if (keys.contains('logo') != config.showLogo) return false;
  if (keys.contains('address') != config.showAddress) return false;
  if (keys.contains('gst') != config.showGst) return false;
  if (keys.contains('qr') != config.showQr) return false;
  if (keys.contains('footer') != config.showFooter) return false;
  return true;
}

void main() {
  setUp(() {
    RuntimeBootstrap.resetForTesting();
  });

  group('ReceiptSectionIds', () {
    test('maps registry and short keys for config compatibility', () {
      expect(ReceiptSectionIds.toConfigKey('receipt.logo'), 'logo');
      expect(ReceiptSectionIds.toConfigKey('receipt.tax'), 'gst');
      expect(ReceiptSectionIds.toConfigKey('gst'), 'gst');
      expect(ReceiptSectionIds.toRegistryId('logo'), 'receipt.logo');
      expect(ReceiptSectionIds.toRegistryId('gst'), 'receipt.tax');
      expect(ReceiptSectionIds.toRegistryId('restaurantName'),
          'receipt.restaurantName');
    });
  });

  group('ReceiptPaletteQuery', () {
    test('catalog is buildable receipt registry subset', () {
      final catalog = ReceiptPaletteQuery.receiptCatalog();
      expect(catalog, isNotEmpty);
      expect(catalog.every((c) => c.category == 'receipt'), isTrue);
      final engine = RuntimeBootstrap.ensureInitialized();
      for (final item in catalog) {
        expect(ComponentRegistry.find(item.id), isNotNull);
        expect(engine.renderer.factory.canCreate(item.id), isTrue);
      }
      expect(catalog.map((c) => c.id), contains('receipt.logo'));
      expect(catalog.map((c) => c.id), contains('receipt.items'));
    });
  });

  group('ReceiptTemplates', () {
    test('exposes six registry-driven presets', () {
      expect(ReceiptTemplates.all, hasLength(6));
      expect(
        ReceiptTemplates.all.map((t) => t.id).toList(),
        [
          ReceiptTemplates.classicRestaurantId,
          ReceiptTemplates.cafeId,
          ReceiptTemplates.qsrId,
          ReceiptTemplates.fineDiningId,
          ReceiptTemplates.retailId,
          ReceiptTemplates.minimalId,
        ],
      );
    });

    test('Classic Restaurant matches ReceiptConfiguration.defaults', () {
      expect(
        ReceiptTemplates.classicRestaurant.configuration,
        ReceiptConfiguration.defaults(),
      );
      expect(
        ReceiptTemplates.matching(ReceiptConfiguration.defaults())?.id,
        ReceiptTemplates.classicRestaurantId,
      );
    });

    test('every preset uses only registry section keys with consistent show*',
        () {
      for (final template in ReceiptTemplates.all) {
        expect(
          ReceiptTemplates.usesOnlyRegistrySections(template.configuration),
          isTrue,
          reason: template.id,
        );
        expect(
          _showFlagMatchesSections(template.configuration),
          isTrue,
          reason: template.id,
        );
        expect(ReceiptTemplates.byId(template.id), same(template));
      }
    });

    test('applyDraft loads template without changing source; Reset restores',
        () {
      final source = ReceiptConfiguration.defaults();
      final controller = ReceiptCanvasController(source);
      controller.applyDraft(ReceiptTemplates.qsr.configuration);
      expect(controller.draft, ReceiptTemplates.qsr.configuration);
      expect(controller.source, source);
      expect(controller.isDirty, isTrue);
      expect(controller.selectedIndex, isNull);
      expect(
        ReceiptTemplates.matching(controller.draft)?.id,
        ReceiptTemplates.qsrId,
      );

      controller.reset(source);
      expect(controller.isDirty, isFalse);
      expect(controller.draft, source);
      controller.dispose();
    });

    test('Fine Dining parse includes restaurantName', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      final defs = engine.receipt.parse(
        ReceiptTemplates.fineDining.configuration,
      );
      expect(
        defs.map((d) => ReceiptSectionIds.toRegistryId(d.id)),
        contains('receipt.restaurantName'),
      );
    });
  });

  group('ReceiptCanvasController', () {
    test('reorder / visibility / add mutate in-memory draft', () {
      final controller = ReceiptCanvasController(
        ReceiptConfiguration.defaults(),
      );
      expect(controller.isDirty, isFalse);
      expect(controller.canAdd('receipt.qr'), isTrue);
      expect(controller.addSection('receipt.qr'), isTrue);
      expect(controller.sections, contains('qr'));
      expect(controller.draft.showQr, isTrue);
      expect(controller.isDirty, isTrue);

      controller.selectByKey('logo');
      controller.setSectionVisible(false);
      expect(controller.draft.showLogo, isFalse);

      controller.selectByKey('items');
      final itemsIndex = controller.selectedIndex!;
      controller.moveSelected(toIndex: 0);
      expect(controller.sections.first, 'items');
      expect(controller.selectedIndex, 0);
      expect(itemsIndex, isNot(0));
      controller.dispose();
    });

    test('duplicate prevention and reset restore baseline', () {
      final source = ReceiptConfiguration.defaults();
      final controller = ReceiptCanvasController(source);
      expect(controller.addSection('logo'), isFalse);
      controller.select(0);
      controller.moveSelected(toIndex: 2);
      expect(controller.isDirty, isTrue);
      controller.reset(source);
      expect(controller.isDirty, isFalse);
      expect(controller.draft, source);
      controller.dispose();
    });

    test('remount-style draft keeps dirty against baseline', () {
      final baseline = ReceiptConfiguration.defaults();
      final dirty = baseline.copyWith(showQr: true, sections: [
        ...baseline.sections,
        'qr',
      ]);
      final controller = ReceiptCanvasController(baseline, draft: dirty);
      expect(controller.isDirty, isTrue);
      expect(controller.source, baseline);
      controller.dispose();
    });
  });

  group('ReceiptConfiguration', () {
    test('json round-trip and equality', () {
      final original = ReceiptConfiguration.defaults().copyWith(
        showQr: true,
        sections: ['header', 'items', 'qr', 'footer'],
      );
      final restored = ReceiptConfiguration.fromJson(original.toJson());
      expect(restored, original);
    });
  });

  group('StudioSection', () {
    test('receiptBuilder is active', () {
      expect(StudioSection.receiptBuilder.isComingSoon, isFalse);
      expect(
        StudioSectionX.activeSections,
        contains(StudioSection.receiptBuilder),
      );
    });
  });

  group('ConfigurationService.updateReceipt', () {
    setUpAll(configureTestDatabase);

    setUp(() async {
      await resetTestDatabase();
      RuntimeBootstrap.resetForTesting();
    });

    test('persists sections and bumps version', () async {
      final boot =
          OrderService.local(enablePolling: false, resetOnStart: true);
      await boot.initialized;
      boot.dispose();
      await ConfigurationService.instance.initialize(isOwner: true);

      final service = ConfigurationService.instance;
      final before = service.configurationVersion;
      final next = service.receipt.copyWith(
        showQr: true,
        sections: [...service.receipt.sections, 'qr'],
      );
      final saved = await service.updateReceipt(next);
      expect(saved.configurationVersion, before + 1);
      expect(saved.receipt.showQr, isTrue);
      expect(saved.receipt.sections, contains('qr'));

      final engine = RuntimeBootstrap.ensureInitialized();
      final defs = engine.receipt.parse(saved.receipt);
      expect(
        defs.map((c) => ComponentIdResolver.canonicalize(c.id)),
        contains('receipt.qr'),
      );
    });
  });
}
