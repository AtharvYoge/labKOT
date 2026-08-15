import 'package:flutter/widgets.dart';

import 'component_id_resolver.dart';
import 'render_component.dart';
import 'render_context.dart';
import 'render_registry.dart';
import 'renderer_factory.dart';

/// Cache key for resolved component definition lists.
class _CacheKey {
  const _CacheKey(this.surface, this.version, this.fingerprint);

  final String surface;
  final int version;
  final String fingerprint;

  @override
  bool operator ==(Object other) =>
      other is _CacheKey &&
      other.surface == surface &&
      other.version == version &&
      other.fingerprint == fingerprint;

  @override
  int get hashCode => Object.hash(surface, version, fingerprint);
}

/// Generic Runtime Render Engine.
///
/// Pipeline: Configuration → resolve/cache definitions → factory → widgets.
///
/// Invalidates caches when [configurationVersion] changes or when
/// [invalidateCache] / [onConfigurationUpdated] is called.
class RuntimeRenderer {
  RuntimeRenderer({
    RenderRegistry? registry,
    RendererFactory? factory,
  }) : registry = registry ?? RenderRegistry() {
    this.factory = factory ?? RendererFactory(this.registry);
  }

  final RenderRegistry registry;
  late final RendererFactory factory;

  final Map<_CacheKey, List<RenderComponent>> _definitionCache = {};

  /// Resolves, filters, and sorts components for a surface; caches the result.
  List<RenderComponent> resolveDefinitions({
    required String surface,
    required RenderContext context,
    required List<RenderComponent> components,
  }) {
    final fingerprint = _fingerprint(components);
    final key = _CacheKey(surface, context.configurationVersion, fingerprint);
    final cached = _definitionCache[key];
    if (cached != null) return cached;

    final resolved = _filterAndSort(context, components);
    _definitionCache[key] = resolved;
    return resolved;
  }

  /// Renders a single component (visibility + feature gates applied).
  Widget? renderComponent(
    RenderContext context,
    RenderComponent component,
  ) {
    if (!_shouldRender(context, component)) return null;
    Widget? widget = factory.create(context, component);
    if (widget == null) return null;
    if (component.width != null || component.height != null) {
      widget = SizedBox(
        width: component.width,
        height: component.height,
        child: widget,
      );
    }
    if (component.padding != null) {
      widget = Padding(padding: component.padding!, child: widget);
    }
    return widget;
  }

  /// Resolves + renders an ordered list of widgets for [surface].
  List<Widget> render({
    required String surface,
    required RenderContext context,
    required List<RenderComponent> components,
  }) {
    final defs = resolveDefinitions(
      surface: surface,
      context: context,
      components: components,
    );
    final out = <Widget>[];
    for (final component in defs) {
      final widget = renderComponent(context, component);
      if (widget != null) out.add(widget);
    }
    return out;
  }

  /// Drops all cached definitions, or only entries matching [version].
  void invalidateCache({int? version}) {
    if (version == null) {
      _definitionCache.clear();
      return;
    }
    _definitionCache.removeWhere((key, _) => key.version == version);
  }

  /// Invalidates when configuration version advances (e.g. WS push).
  void onConfigurationUpdated({required int newVersion}) {
    _definitionCache.clear();
  }

  int get cacheSize => _definitionCache.length;

  bool _shouldRender(RenderContext context, RenderComponent component) {
    if (!component.visible) return false;
    if (component.id.trim().isEmpty) return false;
    return context.isComponentAllowed(
      component.id,
      explicitFeatureKey: component.featureKey,
    );
  }

  List<RenderComponent> _filterAndSort(
    RenderContext context,
    List<RenderComponent> components,
  ) {
    final filtered = components
        .where((c) => _shouldRender(context, c))
        .map(
          (c) => c.copyWith(id: ComponentIdResolver.canonicalize(c.id)),
        )
        .toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    return List.unmodifiable(filtered);
  }

  String _fingerprint(List<RenderComponent> components) {
    final buffer = StringBuffer();
    for (final c in components) {
      buffer
        ..write(c.id)
        ..write('|')
        ..write(c.visible)
        ..write('|')
        ..write(c.order)
        ..write('|')
        ..write(c.width)
        ..write('|')
        ..write(c.height)
        ..write('|')
        ..write(c.featureKey)
        ..write('|')
        ..write(c.props['gridX'])
        ..write('|')
        ..write(c.props['gridY'])
        ..write('|')
        ..write(c.props['gridW'])
        ..write('|')
        ..write(c.props['gridH'])
        ..write('|')
        ..write(c.props['titleOverride'])
        ..write(';');
    }
    return buffer.toString();
  }
}
