import '../runtime/component_id_resolver.dart';

/// Maps ReceiptConfiguration short section keys ↔ Component Registry IDs.
///
/// Config stores short keys (`logo`, `gst`). Registry / Runtime builders use
/// dotted IDs (`receipt.logo`, `receipt.tax`). [ComponentIdResolver] owns the
/// alias table; this helper keeps Studio draft keys config-compatible.
abstract final class ReceiptSectionIds {
  /// Config / draft section key (`gst`, `logo`, `header`, …).
  static String toConfigKey(String registryOrShort) {
    final canonical = ComponentIdResolver.canonicalize(registryOrShort.trim());
    if (canonical.startsWith('receipt.')) {
      final rest = canonical.substring('receipt.'.length);
      // Persisted defaults historically use `gst` for the tax block.
      if (rest == 'tax') return 'gst';
      return rest;
    }
    if (canonical == 'tax') return 'gst';
    return canonical;
  }

  /// Component Registry / builder ID (`receipt.logo`, …).
  static String toRegistryId(String registryOrShort) {
    return ComponentIdResolver.canonicalize(toConfigKey(registryOrShort));
  }

  /// Whether [section] participates in a show* flag on [ReceiptConfiguration].
  static bool hasVisibilityFlag(String registryOrShort) {
    switch (toConfigKey(registryOrShort)) {
      case 'logo':
      case 'address':
      case 'gst':
      case 'qr':
      case 'footer':
        return true;
      default:
        return false;
    }
  }
}
