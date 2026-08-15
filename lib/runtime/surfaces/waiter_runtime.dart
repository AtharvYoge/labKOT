import 'package:flutter/widgets.dart';

import '../../models/configuration/configuration_sections.dart';
import '../render_component.dart';
import '../render_context.dart';
import '../runtime_renderer.dart';

/// Future waiter layout: Configuration → Renderer → Waiter Home.
///
/// Architecture only — does not redesign Waiter UI.
abstract class WaiterRuntime {
  List<RenderComponent> parse(WaiterConfiguration config);

  List<Widget> build(RenderContext context, WaiterConfiguration config);
}

/// Default waiter runtime that maps known layout toggles to component IDs.
class DefaultWaiterRuntime implements WaiterRuntime {
  const DefaultWaiterRuntime(this.renderer);

  final RuntimeRenderer renderer;

  static const surface = 'waiter';

  @override
  List<RenderComponent> parse(WaiterConfiguration config) {
    final components = <RenderComponent>[
      const RenderComponent(
        id: 'waiter.tableGrid',
        type: 'grid',
        visible: true,
        order: 0,
      ),
    ];
    if (config.quickBillButton) {
      components.add(
        const RenderComponent(
          id: 'waiter.quickBill',
          type: 'action',
          visible: true,
          order: 1,
        ),
      );
    }
    return components;
  }

  @override
  List<Widget> build(RenderContext context, WaiterConfiguration config) {
    return renderer.render(
      surface: surface,
      context: context,
      components: parse(config),
    );
  }
}
