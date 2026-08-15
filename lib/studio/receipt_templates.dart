import '../models/configuration/configuration_sections.dart';
import 'component_registry.dart';
import 'receipt_section_ids.dart';

/// Studio-only receipt layout preset — seeds an editable [ReceiptConfiguration].
///
/// Not a configuration section and not a render/print path. Apply via
/// [ReceiptCanvasController.applyDraft]; persistence stays on Studio Save.
class ReceiptTemplate {
  const ReceiptTemplate({
    required this.id,
    required this.label,
    required this.configuration,
    this.description,
  });

  final String id;
  final String label;
  final String? description;
  final ReceiptConfiguration configuration;
}

/// Registry-driven Receipt Builder templates.
///
/// Presets use only existing short section keys / show* flags that map to
/// [ComponentRegistry] receipt entries.
abstract final class ReceiptTemplates {
  static const classicRestaurantId = 'classic_restaurant';
  static const cafeId = 'cafe';
  static const qsrId = 'qsr';
  static const fineDiningId = 'fine_dining';
  static const retailId = 'retail';
  static const minimalId = 'minimal';

  /// Config keys allowed in templates (registry-backed via [ReceiptSectionIds]).
  static const knownSectionKeys = <String>{
    'header',
    'logo',
    'restaurantName',
    'address',
    'items',
    'totals',
    'gst',
    'qr',
    'footer',
  };

  static final List<ReceiptTemplate> all = List.unmodifiable([
    classicRestaurant,
    cafe,
    qsr,
    fineDining,
    retail,
    minimal,
  ]);

  /// Default LabKOT receipt — identical to [ReceiptConfiguration.defaults].
  static final ReceiptTemplate classicRestaurant = ReceiptTemplate(
    id: classicRestaurantId,
    label: 'Classic Restaurant',
    description: 'Header, logo, address, items, totals, GST, footer',
    configuration: ReceiptConfiguration.defaults(),
  );

  static final ReceiptTemplate cafe = ReceiptTemplate(
    id: cafeId,
    label: 'Café',
    description: 'Friendly slip without GST or QR',
    configuration: ReceiptConfiguration(
      sections: const [
        'header',
        'logo',
        'address',
        'items',
        'totals',
        'footer',
      ],
      showLogo: true,
      showAddress: true,
      showGst: false,
      showQr: false,
      showFooter: true,
      copyProfiles: ReceiptCopyProfile.defaultsCatalog(),
    ),
  );

  static final ReceiptTemplate qsr = ReceiptTemplate(
    id: qsrId,
    label: 'QSR',
    description: 'Fast ticket with GST + QR, no logo/address',
    configuration: ReceiptConfiguration(
      sections: const [
        'header',
        'items',
        'totals',
        'gst',
        'qr',
        'footer',
      ],
      showLogo: false,
      showAddress: false,
      showGst: true,
      showQr: true,
      showFooter: true,
      copyProfiles: ReceiptCopyProfile.defaultsCatalog(),
    ),
  );

  static final ReceiptTemplate fineDining = ReceiptTemplate(
    id: fineDiningId,
    label: 'Fine Dining',
    description: 'Name + address branding with full tax block',
    configuration: ReceiptConfiguration(
      sections: const [
        'header',
        'logo',
        'restaurantName',
        'address',
        'items',
        'totals',
        'gst',
        'footer',
      ],
      showLogo: true,
      showAddress: true,
      showGst: true,
      showQr: false,
      showFooter: true,
      copyProfiles: ReceiptCopyProfile.defaultsCatalog(),
    ),
  );

  static final ReceiptTemplate retail = ReceiptTemplate(
    id: retailId,
    label: 'Retail',
    description: 'Logo-led slip with GST + QR, no address',
    configuration: ReceiptConfiguration(
      sections: const [
        'logo',
        'header',
        'items',
        'totals',
        'gst',
        'qr',
        'footer',
      ],
      showLogo: true,
      showAddress: false,
      showGst: true,
      showQr: true,
      showFooter: true,
      copyProfiles: ReceiptCopyProfile.defaultsCatalog(),
    ),
  );

  static final ReceiptTemplate minimal = ReceiptTemplate(
    id: minimalId,
    label: 'Minimal',
    description: 'Header, items, totals, footer only',
    configuration: ReceiptConfiguration(
      sections: const [
        'header',
        'items',
        'totals',
        'footer',
      ],
      showLogo: false,
      showAddress: false,
      showGst: false,
      showQr: false,
      showFooter: true,
      copyProfiles: ReceiptCopyProfile.defaultsCatalog(),
    ),
  );

  static ReceiptTemplate? byId(String id) {
    for (final template in all) {
      if (template.id == id) return template;
    }
    return null;
  }

  /// First preset whose configuration equals [config], if any.
  static ReceiptTemplate? matching(ReceiptConfiguration config) {
    for (final template in all) {
      if (template.configuration == config) return template;
    }
    return null;
  }

  /// True when every section key maps to a receipt registry component.
  static bool usesOnlyRegistrySections(ReceiptConfiguration config) {
    for (final raw in config.sections) {
      final key = ReceiptSectionIds.toConfigKey(raw);
      if (!knownSectionKeys.contains(key)) return false;
      final registryId = ReceiptSectionIds.toRegistryId(key);
      if (ComponentRegistry.find(registryId) == null) return false;
    }
    return true;
  }
}
