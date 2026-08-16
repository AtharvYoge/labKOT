import 'configuration_sections.dart';
import 'configuration_snapshot.dart';
import 'location_profile.dart';

/// Merges brand (shared) and location (site) configuration slices.
///
/// Hardware sections (`printers`, `quikot`) always stay on the local location
/// snapshot so LAN kitchen/print workflows are never overwritten by brand sync.
abstract final class LocationConfigMerger {
  /// Resolve an active edge snapshot from brand base + location overrides.
  ///
  /// - Brand sections: taken from [brandBase] when present
  /// - Location sections: taken from [locationOverrides]
  /// - Hardware: always from [locationOverrides] (or [localHardware] fallback)
  static ConfigurationSnapshot mergeBrandAndLocation({
    required ConfigurationSnapshot brandBase,
    required ConfigurationSnapshot locationOverrides,
    ConfigurationSnapshot? localHardware,
    LocationId? locationId,
    int? brandConfigurationVersion,
    int? locationConfigurationVersion,
    int? configurationVersion,
  }) {
    final hardware = localHardware ?? locationOverrides;
    final resolvedId =
        locationId ??
        locationOverrides.locationId ??
        brandBase.locationId ??
        LocationProfile.defaultId;

    return ConfigurationSnapshot(
      configurationVersion:
          configurationVersion ?? locationOverrides.configurationVersion,
      locationId: resolvedId,
      brandConfigurationVersion:
          brandConfigurationVersion ??
          brandBase.brandConfigurationVersion ??
          brandBase.configurationVersion,
      locationConfigurationVersion:
          locationConfigurationVersion ??
          locationOverrides.locationConfigurationVersion ??
          locationOverrides.configurationVersion,
      updatedAt: DateTime.now(),
      // Location-owned
      restaurant: locationOverrides.restaurant,
      waiter: locationOverrides.waiter,
      counter: locationOverrides.counter,
      // Brand-shared (prefer brand base)
      branding: brandBase.branding,
      entities: brandBase.entities,
      features: _mergeFeatures(brandBase.features, locationOverrides.features),
      dashboard: brandBase.dashboard,
      receipt: brandBase.receipt,
      workflow: brandBase.workflow,
      // Hardware — never from brand
      printers: hardware.printers,
      quikot: hardware.quikot,
      locations: locationOverrides.locations.profiles.isEmpty
          ? brandBase.locations
          : locationOverrides.locations,
    );
  }

  /// Brand policy wins for enabling modules; location may only turn flags off.
  static FeatureConfiguration _mergeFeatures(
    FeatureConfiguration brand,
    FeatureConfiguration location,
  ) {
    final merged = <String, bool>{};
    for (final key in FeatureConfiguration.knownKeys) {
      final brandOn = brand.isEnabled(key);
      final locationOn = location.flags.containsKey(key)
          ? location.isEnabled(key)
          : true;
      // Location can disable a brand-enabled flag, not invent enables against brand off
      // except for location-local ops flags that brand left unspecified — keep brand default.
      merged[key] = brandOn && locationOn;
    }
    return FeatureConfiguration(flags: merged);
  }

  /// Project only brand-owned sections for cloud brand PUT/GET.
  static ConfigurationSnapshot brandSlice(ConfigurationSnapshot full) {
    final empty = ConfigurationSnapshot.defaults(version: 0);
    return empty.copyWith(
      configurationVersion:
          full.brandConfigurationVersion ?? full.configurationVersion,
      brandConfigurationVersion:
          full.brandConfigurationVersion ?? full.configurationVersion,
      locationId: full.locationId,
      branding: full.branding,
      entities: full.entities,
      features: full.features,
      dashboard: full.dashboard,
      receipt: full.receipt,
      workflow: full.workflow,
    );
  }

  /// Project location-owned + hardware sections for location cloud sync.
  static ConfigurationSnapshot locationSlice(ConfigurationSnapshot full) {
    final empty = ConfigurationSnapshot.defaults(version: 0);
    return empty.copyWith(
      configurationVersion:
          full.locationConfigurationVersion ?? full.configurationVersion,
      locationConfigurationVersion:
          full.locationConfigurationVersion ?? full.configurationVersion,
      locationId: full.effectiveLocationId,
      restaurant: full.restaurant,
      waiter: full.waiter,
      counter: full.counter,
      printers: full.printers,
      quikot: full.quikot,
      locations: full.locations,
      // Keep features as location overlay (disable-only) for round-trip
      features: full.features,
    );
  }
}
