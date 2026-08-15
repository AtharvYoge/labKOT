import '../runtime/runtime_bootstrap.dart';
import 'component_registry.dart';
import 'dashboard_palette_query.dart';

/// Palette helpers for the Receipt Builder (mirrors [DashboardPaletteQuery]).
abstract final class ReceiptPaletteQuery {
  static const receiptCategory = 'receipt';

  /// Receipt-category descriptors that Runtime can render.
  static List<StudioComponentDescriptor> receiptCatalog() {
    RuntimeBootstrap.ensureInitialized();
    final factory = RuntimeBootstrap.engine.renderer.factory;
    return ComponentRegistry.byCategory(receiptCategory)
        .where((c) => factory.canCreate(c.id))
        .toList();
  }

  static Map<String, List<StudioComponentDescriptor>> searchableGroups({
    String query = '',
    List<StudioComponentDescriptor>? source,
  }) {
    final catalog = source ?? receiptCatalog();
    return DashboardPaletteQuery.groupBySection(
      DashboardPaletteQuery.filter(catalog, query: query),
    );
  }
}
