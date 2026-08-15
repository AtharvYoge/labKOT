import 'component_registry.dart';
import 'dashboard_palette_query.dart';

/// Searchable, category-grouped action palette helpers for the Workflow Builder.
///
/// Sources IDs from [ComponentRegistry] (workflow category). Grouping uses
/// [StudioComponentDescriptor.groupLabel] (Flow / Actions). Duplicate policy
/// and default props come from [WorkflowNodeTemplates] via the canvas controller.
abstract final class WorkflowPaletteQuery {
  static const workflowCategory = 'workflow';

  /// All workflow-category descriptors from the Component Registry.
  static List<StudioComponentDescriptor> workflowCatalog() {
    return ComponentRegistry.byCategory(workflowCategory);
  }

  /// Filter then group by palette section (Flow, Actions, …).
  static Map<String, List<StudioComponentDescriptor>> searchableGroups({
    String query = '',
    List<StudioComponentDescriptor>? source,
  }) {
    final catalog = source ?? workflowCatalog();
    return DashboardPaletteQuery.groupBySection(
      DashboardPaletteQuery.filter(catalog, query: query),
    );
  }
}
