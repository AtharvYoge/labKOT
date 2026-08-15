import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/configuration/configuration_sections.dart';
import '../models/configuration/configuration_snapshot.dart';
import 'component_id_resolver.dart';

/// Immutable environment passed to every component builder.
///
/// Builders resolve labels, feature flags, branding, and screen metrics
/// through this object — never via hardcoded strings or global lookups.
class RenderContext {
  const RenderContext({
    required this.snapshot,
    required this.screenSize,
    required this.platform,
    this.theme,
    this.locale,
    this.extra = const {},
  });

  /// Current restaurant configuration.
  final ConfigurationSnapshot snapshot;

  /// Optional Flutter [ThemeData] when rendering inside a Material tree.
  final ThemeData? theme;

  /// Logical screen size for responsive builders.
  final Size screenSize;

  /// Target platform (iOS / Android / Windows / …).
  final TargetPlatform platform;

  /// Active locale; falls back to branding language when null.
  final Locale? locale;

  /// Opaque extras for surface-specific runtimes (receipt order data, etc.).
  final Map<String, Object?> extra;

  RestaurantConfiguration get restaurant => snapshot.restaurant;
  BrandingConfiguration get branding => snapshot.branding;
  FeatureConfiguration get features => snapshot.features;
  EntityConfiguration get entities => snapshot.entities;
  int get configurationVersion => snapshot.configurationVersion;

  String get language =>
      locale?.languageCode ?? branding.defaultLanguage;

  /// Resolves entity terminology (e.g. `table` → `Cabana`).
  String label(String entityKey) => entities.label(entityKey);

  /// Alias for [label] — preferred call site for production UI adoption.
  String entity(String entityKey) => label(entityKey);

  /// Feature-flag check. Unknown keys are treated as disabled.
  bool isFeatureEnabled(String featureKey) => features.isEnabled(featureKey);

  /// Whether a component should render given feature configuration.
  ///
  /// Checks [explicitFeatureKey] first, then the default gate for [componentId].
  bool isComponentAllowed(String componentId, {String? explicitFeatureKey}) {
    final key = explicitFeatureKey ??
        ComponentIdResolver.featureKeyFor(componentId);
    if (key == null) return true;
    return isFeatureEnabled(key);
  }

  /// Display name preferring branding appName, then restaurant name.
  String get appDisplayName {
    final branded = branding.appName.trim();
    if (branded.isNotEmpty) return branded;
    return restaurant.name;
  }

  RenderContext copyWith({
    ConfigurationSnapshot? snapshot,
    ThemeData? theme,
    Size? screenSize,
    TargetPlatform? platform,
    Locale? locale,
    Map<String, Object?>? extra,
  }) {
    return RenderContext(
      snapshot: snapshot ?? this.snapshot,
      theme: theme ?? this.theme,
      screenSize: screenSize ?? this.screenSize,
      platform: platform ?? this.platform,
      locale: locale ?? this.locale,
      extra: extra ?? this.extra,
    );
  }

  /// Convenience constructor from a [BuildContext] when available.
  factory RenderContext.fromBuildContext(
    BuildContext context, {
    required ConfigurationSnapshot snapshot,
    ThemeData? theme,
    Map<String, Object?> extra = const {},
  }) {
    final media = MediaQuery.maybeOf(context);
    return RenderContext(
      snapshot: snapshot,
      theme: theme,
      screenSize: media?.size ?? const Size(1024, 768),
      platform: defaultTargetPlatform,
      locale: Localizations.maybeLocaleOf(context),
      extra: extra,
    );
  }
}
