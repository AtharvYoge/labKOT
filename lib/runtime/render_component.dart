import 'package:flutter/widgets.dart';

/// Layout metadata for a single renderable component.
///
/// Future Studio builders (Dashboard / Receipt / Waiter / Counter) persist
/// this shape. The Runtime Render Engine interprets it into widgets.
class RenderComponent {
  const RenderComponent({
    required this.id,
    this.type,
    this.visible = true,
    this.order = 0,
    this.width,
    this.height,
    this.padding,
    this.featureKey,
    this.props = const {},
  });

  /// Canonical or aliased component ID (e.g. `dashboard.revenue`, `kpi_row`).
  final String id;

  /// Optional semantic type from layout JSON (`kpi`, `tables`, …).
  final String? type;

  /// When false, the renderer skips this component.
  final bool visible;

  /// Sort key — lower values render first.
  final int order;

  final double? width;
  final double? height;

  /// Optional padding from layout metadata.
  final EdgeInsetsGeometry? padding;

  /// Optional feature flag that must be enabled for this component.
  final String? featureKey;

  /// Opaque builder-specific properties.
  final Map<String, dynamic> props;

  /// Parses Studio / DashboardConfiguration widget maps.
  ///
  /// Expected keys: `id`, `type`, `visible`, `order`, `width`, `height`,
  /// `padding`, `featureKey`, plus arbitrary extras retained in [props].
  factory RenderComponent.fromJson(Map<String, dynamic> json) {
    final paddingRaw = json['padding'];
    EdgeInsetsGeometry? padding;
    if (paddingRaw is num) {
      padding = EdgeInsets.all(paddingRaw.toDouble());
    } else if (paddingRaw is Map) {
      padding = EdgeInsets.only(
        left: (paddingRaw['left'] as num?)?.toDouble() ?? 0,
        top: (paddingRaw['top'] as num?)?.toDouble() ?? 0,
        right: (paddingRaw['right'] as num?)?.toDouble() ?? 0,
        bottom: (paddingRaw['bottom'] as num?)?.toDouble() ?? 0,
      );
    }

    final known = {
      'id',
      'type',
      'visible',
      'order',
      'width',
      'height',
      'padding',
      'featureKey',
      'size',
      'layout',
    };

    final props = <String, dynamic>{};
    json.forEach((key, value) {
      if (!known.contains(key)) props[key] = value;
    });
    // Preserve size/layout hints for future builders without promoting them.
    if (json['size'] != null) props['size'] = json['size'];
    if (json['layout'] != null) props['layout'] = json['layout'];

    return RenderComponent(
      id: (json['id'] ?? json['componentId'] ?? '').toString(),
      type: json['type']?.toString(),
      visible: json['visible'] as bool? ?? true,
      order: (json['order'] as num?)?.toInt() ?? 0,
      width: (json['width'] as num?)?.toDouble(),
      height: (json['height'] as num?)?.toDouble(),
      padding: padding,
      featureKey: json['featureKey']?.toString(),
      props: props,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        if (type != null) 'type': type,
        'visible': visible,
        'order': order,
        if (width != null) 'width': width,
        if (height != null) 'height': height,
        if (featureKey != null) 'featureKey': featureKey,
        ...props,
      };

  RenderComponent copyWith({
    String? id,
    String? type,
    bool? visible,
    int? order,
    double? width,
    double? height,
    EdgeInsetsGeometry? padding,
    String? featureKey,
    Map<String, dynamic>? props,
  }) {
    return RenderComponent(
      id: id ?? this.id,
      type: type ?? this.type,
      visible: visible ?? this.visible,
      order: order ?? this.order,
      width: width ?? this.width,
      height: height ?? this.height,
      padding: padding ?? this.padding,
      featureKey: featureKey ?? this.featureKey,
      props: props ?? this.props,
    );
  }
}
