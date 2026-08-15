import 'package:flutter/widgets.dart';

import 'component_id_resolver.dart';
import 'render_component.dart';
import 'render_context.dart';
import 'render_registry.dart';

/// Factory that resolves component IDs to widgets via [RenderRegistry].
///
/// Canonicalizes aliases (`kpi_row` → `dashboard.revenue`) before lookup.
/// No reflection — pure map lookup.
class RendererFactory {
  RendererFactory(this.registry);

  final RenderRegistry registry;

  /// Returns the builder for [componentId], or null when unregistered.
  RenderWidgetBuilder? resolveBuilder(String componentId) {
    final canonical = ComponentIdResolver.canonicalize(componentId);
    return registry.lookup(canonical) ?? registry.lookup(componentId);
  }

  /// Creates a widget for [component], or null when no builder is registered.
  Widget? create(RenderContext context, RenderComponent component) {
    final builder = resolveBuilder(component.id);
    if (builder == null) return null;
    return builder(context, component);
  }

  bool canCreate(String componentId) => resolveBuilder(componentId) != null;
}
