import '../runtime/runtime_bootstrap.dart';
import 'component_registry.dart';

/// Pure helpers for the Dashboard Builder component palette.
///
/// Sources IDs from [ComponentRegistry], gated to IDs that have a registered
/// Runtime builder (unbuildable catalog entries stay out of the palette).
abstract final class DashboardPaletteQuery {
  static const dashboardCategory = 'dashboard';

  /// Dashboard-category descriptors that Runtime can actually render.
  static List<StudioComponentDescriptor> dashboardCatalog() {
    RuntimeBootstrap.ensureInitialized();
    final factory = RuntimeBootstrap.engine.renderer.factory;
    return ComponentRegistry.byCategory(dashboardCategory)
        .where((c) => factory.canCreate(c.id))
        .toList();
  }

  /// Case-insensitive filter over label, id, description, group, and category.
  static List<StudioComponentDescriptor> filter(
    List<StudioComponentDescriptor> source, {
    String query = '',
  }) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return List<StudioComponentDescriptor>.of(source);
    return source
        .where(
          (c) =>
              c.label.toLowerCase().contains(q) ||
              c.id.toLowerCase().contains(q) ||
              (c.description?.toLowerCase().contains(q) ?? false) ||
              c.groupLabel.toLowerCase().contains(q) ||
              c.category.toLowerCase().contains(q),
        )
        .toList();
  }

  /// Groups descriptors by [StudioComponentDescriptor.groupLabel],
  /// preserving first-seen group order and item order within each group.
  static Map<String, List<StudioComponentDescriptor>> groupBySection(
    List<StudioComponentDescriptor> items,
  ) {
    final map = <String, List<StudioComponentDescriptor>>{};
    for (final item in items) {
      map.putIfAbsent(item.groupLabel, () => []).add(item);
    }
    return map;
  }

  /// Filter then group — the palette's single query path.
  static Map<String, List<StudioComponentDescriptor>> searchableGroups({
    String query = '',
    List<StudioComponentDescriptor>? source,
  }) {
    final catalog = source ?? dashboardCatalog();
    return groupBySection(filter(catalog, query: query));
  }
}
