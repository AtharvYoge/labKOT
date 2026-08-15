import 'package:flutter/widgets.dart';

import '../../models/configuration/configuration_sections.dart';
import '../render_component.dart';
import '../render_context.dart';
import '../runtime_renderer.dart';

/// Future counter layout: Counter configuration → Renderer → Counter Layout.
///
/// Architecture only — does not redesign Counter shell.
abstract class CounterRuntime {
  List<RenderComponent> parse(CounterConfiguration config);

  List<Widget> build(RenderContext context, CounterConfiguration config);
}

/// Maps counter module IDs through the Runtime Renderer (feature-gated).
class DefaultCounterRuntime implements CounterRuntime {
  const DefaultCounterRuntime(this.renderer);

  final RuntimeRenderer renderer;

  static const surface = 'counter';

  @override
  List<RenderComponent> parse(CounterConfiguration config) {
    // Prefer explicit module slots; dashboardWidgetIds remain dashboard-scoped.
    return const [
      RenderComponent(
        id: 'counter.sales',
        type: 'module',
        visible: true,
        order: 0,
        featureKey: 'salesModule',
      ),
      RenderComponent(
        id: 'counter.reports',
        type: 'module',
        visible: true,
        order: 1,
        featureKey: 'reportsModule',
      ),
    ];
  }

  @override
  List<Widget> build(RenderContext context, CounterConfiguration config) {
    return renderer.render(
      surface: surface,
      context: context,
      components: parse(config),
    );
  }
}
