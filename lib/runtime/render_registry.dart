import 'package:flutter/widgets.dart';

import 'render_component.dart';
import 'render_context.dart';

/// Builds a Flutter widget from layout metadata + [RenderContext].
typedef RenderWidgetBuilder = Widget Function(
  RenderContext context,
  RenderComponent component,
);

/// Optional typed builder class for packages that prefer OOP registration.
abstract class RenderComponentBuilder {
  String get componentId;

  Widget build(RenderContext context, RenderComponent component);
}

/// Extensible map of component ID → widget builder.
///
/// Prefer [register] over giant switch statements. Future Studio modules
/// register builders at bootstrap; the Runtime Renderer only looks them up.
class RenderRegistry {
  RenderRegistry();

  final Map<String, RenderWidgetBuilder> _builders = {};

  /// Registers (or replaces) a builder for [componentId].
  void register(String componentId, RenderWidgetBuilder builder) {
    _builders[componentId] = builder;
  }

  /// Registers a [RenderComponentBuilder] instance.
  void registerBuilder(RenderComponentBuilder builder) {
    _builders[builder.componentId] = builder.build;
  }

  /// Removes a builder. Returns true if one existed.
  bool unregister(String componentId) => _builders.remove(componentId) != null;

  RenderWidgetBuilder? lookup(String componentId) => _builders[componentId];

  bool contains(String componentId) => _builders.containsKey(componentId);

  Iterable<String> get registeredIds => _builders.keys;

  int get length => _builders.length;

  void clear() => _builders.clear();
}
