import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/studio/component_registry.dart';
import 'package:restaurant_pos/studio/studio_validators.dart';

void main() {
  group('StudioValidators', () {
    test('required / email / tax', () {
      expect(StudioValidators.required(''), isNotNull);
      expect(StudioValidators.required('Cafe'), isNull);
      expect(StudioValidators.email('bad'), isNotNull);
      expect(StudioValidators.email('a@b.co'), isNull);
      expect(StudioValidators.taxPercent('5'), isNull);
      expect(StudioValidators.taxPercent('120'), isNotNull);
    });

    test('hex color parse', () {
      expect(StudioValidators.parseHexColor('#0D9488').isValid, isTrue);
      expect(StudioValidators.parseHexColor('zz').isValid, isFalse);
    });
  });

  group('RestaurantConfiguration.taxRate', () {
    test('converts Studio percent into the billing fractional rate', () {
      expect(RestaurantConfiguration.defaults().taxRate, 0.05);
      expect(
        RestaurantConfiguration.defaults().copyWith(taxPercent: 18).taxRate,
        0.18,
      );
    });
  });

  group('RestaurantConfiguration.displayName', () {
    test('falls back to LabKOT for empty, whitespace, and factory default', () {
      expect(RestaurantConfiguration.defaults().displayName, 'LabKOT');
      expect(
        RestaurantConfiguration.defaults().copyWith(name: '').displayName,
        'LabKOT',
      );
      expect(
        RestaurantConfiguration.defaults().copyWith(name: '  ').displayName,
        'LabKOT',
      );
    });

    test('uses the saved Studio restaurant name', () {
      expect(
        RestaurantConfiguration.defaults()
            .copyWith(name: '  Cafe Atlas  ')
            .displayName,
        'Cafe Atlas',
      );
    });
  });

  group('ComponentRegistry', () {
    test('contains foundation component IDs', () {
      expect(ComponentRegistry.find('dashboard.revenue'), isNotNull);
      expect(ComponentRegistry.find('receipt.items'), isNotNull);
      expect(ComponentRegistry.find('waiter.quickBill'), isNotNull);
      expect(ComponentRegistry.find('counter.sales'), isNotNull);
      expect(ComponentRegistry.byCategory('dashboard'), isNotEmpty);
    });

    test('register extends catalog', () {
      ComponentRegistry.register(
        const StudioComponentDescriptor(
          id: 'dashboard.customTest',
          category: 'dashboard',
          label: 'Custom',
        ),
      );
      expect(ComponentRegistry.find('dashboard.customTest')?.label, 'Custom');
    });
  });
}
