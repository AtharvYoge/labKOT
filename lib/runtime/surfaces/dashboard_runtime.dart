import 'package:flutter/widgets.dart';

import '../../models/configuration/configuration_sections.dart';
import '../../studio/component_registry.dart';
import '../component_id_resolver.dart';
import '../render_component.dart';
import '../render_context.dart';
import '../runtime_renderer.dart';

/// Dashboard surface runtime — Configuration.layout → RuntimeRenderer → widgets.
///
/// Owns grid interpretation (x / y / width / height / visible). Does not create
/// a parallel renderer; reuses [RuntimeRenderer] + [RendererFactory].
class DashboardRuntime {
  const DashboardRuntime(this.renderer);

  final RuntimeRenderer renderer;

  static const surface = 'dashboard';
  static const gridColumns = 12;

  static const _propX = 'gridX';
  static const _propY = 'gridY';
  static const _propW = 'gridW';
  static const _propH = 'gridH';
  static const _propTitle = 'titleOverride';

  /// Converts [DashboardConfiguration.layout] into [RenderComponent]s.
  ///
  /// Grid units live in [RenderComponent.props] — never as pixel [width]/[height]
  /// (those would incorrectly force [SizedBox] constraints in [RuntimeRenderer]).
  List<RenderComponent> parse(DashboardConfiguration config) {
    final components = <RenderComponent>[];
    for (final item in config.layout) {
      final id = ComponentIdResolver.canonicalize(item.componentId);
      if (id.isEmpty) continue;
      // Unknown catalog IDs are skipped (fail gracefully).
      if (ComponentRegistry.find(id) == null) continue;
      final title = item.titleOverride?.trim();
      components.add(
        RenderComponent(
          id: id,
          visible: item.visible,
          order: item.y * 1000 + item.x,
          props: {
            _propX: item.x,
            _propY: item.y,
            _propW: item.width,
            _propH: item.height,
            if (title != null && title.isNotEmpty) _propTitle: title,
          },
        ),
      );
    }
    return components;
  }

  /// Resolved definitions (visibility / feature / order) — cached by renderer.
  List<RenderComponent> resolve(
    RenderContext context,
    DashboardConfiguration config,
  ) {
    return renderer.resolveDefinitions(
      surface: surface,
      context: context,
      components: parse(config),
    );
  }

  /// Flat widget list (no grid chrome) — useful for tests.
  List<Widget> build(RenderContext context, DashboardConfiguration config) {
    return renderer.render(
      surface: surface,
      context: context,
      components: parse(config),
    );
  }

  /// Layout-aware dashboard body driven solely by [config.layout].
  ///
  /// Optional [attentionSlot] fills leading empty grid space on a row
  /// (production pending-bills row leaves x=0..5 free for attention chrome).
  Widget buildBody(
    RenderContext context,
    DashboardConfiguration config, {
    Widget? attentionSlot,
  }) {
    final defs = resolve(context, config);
    final built = <String, Widget>{};
    for (final component in defs) {
      // Skip IDs with no registered builder (unknown / future components).
      if (!renderer.factory.canCreate(component.id)) continue;
      final widget = renderer.renderComponent(context, component);
      if (widget != null) built[component.id] = widget;
    }

    if (built.isEmpty) return const SizedBox.shrink();

    final byRow = <int, List<RenderComponent>>{};
    for (final component in defs) {
      if (!built.containsKey(component.id)) continue;
      final y = _gridY(component);
      byRow.putIfAbsent(y, () => []).add(component);
    }

    final rowYs = byRow.keys.toList()..sort();
    final sideBySide = context.screenSize.width >= 900;
    var attentionUsed = false;

    final rows = <Widget>[];
    for (final y in rowYs) {
      final row = byRow[y]!
        ..sort((a, b) => _gridX(a).compareTo(_gridX(b)));
      final useAttention =
          attentionSlot != null && !attentionUsed && _rowHasLeadingGap(row);
      rows.add(
        _buildRow(
          row: row,
          built: built,
          sideBySide: sideBySide,
          attentionSlot: useAttention ? attentionSlot : null,
        ),
      );
      if (useAttention) attentionUsed = true;
    }

    if (attentionSlot != null && !attentionUsed) {
      rows.add(attentionSlot);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          rows[i],
        ],
      ],
    );
  }

  bool _rowHasLeadingGap(List<RenderComponent> row) {
    if (row.isEmpty) return false;
    return _gridX(row.first) > 0;
  }

  Widget _buildRow({
    required List<RenderComponent> row,
    required Map<String, Widget> built,
    required bool sideBySide,
    Widget? attentionSlot,
  }) {
    if (!sideBySide) {
      return Column(
        children: [
          if (attentionSlot != null) ...[
            attentionSlot,
            const SizedBox(height: 12),
          ],
          for (var i = 0; i < row.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            built[row[i].id]!,
          ],
        ],
      );
    }

    final cells = <Widget>[];
    var cursor = 0;

    void addFlex(int flex, Widget child) {
      if (flex <= 0) return;
      if (cells.isNotEmpty) cells.add(const SizedBox(width: 12));
      cells.add(Expanded(flex: flex, child: child));
    }

    if (attentionSlot != null && _gridX(row.first) > 0) {
      final gap = _gridX(row.first) - cursor;
      addFlex(gap, attentionSlot);
      cursor = _gridX(row.first);
    }

    for (final component in row) {
      final x = _gridX(component);
      final w = _gridW(component);
      if (x > cursor) {
        addFlex(x - cursor, const SizedBox.shrink());
        cursor = x;
      }
      addFlex(w, built[component.id]!);
      cursor = x + w;
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: cells,
    );
  }

  int _gridX(RenderComponent c) => (c.props[_propX] as int?) ?? 0;
  int _gridY(RenderComponent c) => (c.props[_propY] as int?) ?? c.order;
  int _gridW(RenderComponent c) {
    final w = (c.props[_propW] as int?) ?? 1;
    return w < 1 ? 1 : w;
  }

  // gridH is forwarded in props for Studio / future row-span layout; the
  // current flex row builder only consumes width within a shared row.
}
