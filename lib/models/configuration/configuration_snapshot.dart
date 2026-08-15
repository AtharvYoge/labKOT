import 'configuration_sections.dart';
import 'location_profile.dart';

/// Stable section keys persisted in `configuration_sections.section_key`.
abstract final class ConfigurationSectionKey {
  static const restaurant = 'restaurant';
  static const branding = 'branding';
  static const features = 'features';
  static const entities = 'entities';
  static const workflow = 'workflow';
  static const dashboard = 'dashboard';
  static const receipt = 'receipt';
  static const waiter = 'waiter';
  static const counter = 'counter';
  static const printers = 'printers';
  static const quikot = 'quikot';
  static const locations = 'locations';

  static const all = [
    restaurant,
    branding,
    features,
    entities,
    workflow,
    dashboard,
    receipt,
    waiter,
    counter,
    printers,
    quikot,
    locations,
  ];
}

/// Immutable, versioned configuration snapshot for the whole restaurant.
///
/// Applications read this via [ConfigurationService] — never from SQLite
/// directly. Studio (Step 6+) will mutate sections through the same service.
///
/// Multi-location: optional [locationId] tags this edge's resolved snapshot.
/// LAN clients still consume one blob; brand/location cloud versions are cursors.
class ConfigurationSnapshot {
  const ConfigurationSnapshot({
    required this.configurationVersion,
    required this.restaurant,
    required this.branding,
    required this.features,
    required this.entities,
    required this.workflow,
    required this.dashboard,
    required this.receipt,
    required this.waiter,
    required this.counter,
    required this.printers,
    required this.quikot,
    this.locations = const LocationsConfiguration(),
    this.locationId,
    this.brandConfigurationVersion,
    this.locationConfigurationVersion,
    this.updatedAt,
  });

  final int configurationVersion;
  final RestaurantConfiguration restaurant;
  final BrandingConfiguration branding;
  final FeatureConfiguration features;
  final EntityConfiguration entities;
  final WorkflowConfiguration workflow;
  final DashboardConfiguration dashboard;
  final ReceiptConfiguration receipt;
  final WaiterConfiguration waiter;
  final CounterConfiguration counter;
  final PrinterPreferences printers;
  final QuikotDevicePreferences quikot;

  /// Registry of known sites + active bind (optional multi-location).
  final LocationsConfiguration locations;

  /// Active location for this edge (`null` ⇒ [LocationProfile.defaultId]).
  final LocationId? locationId;

  /// Cloud cursor for shared brand slices.
  final int? brandConfigurationVersion;

  /// Cloud cursor for location-owned overrides.
  final int? locationConfigurationVersion;

  final DateTime? updatedAt;

  /// Resolved location id for sync / envelopes.
  LocationId get effectiveLocationId {
    final raw = locationId?.trim();
    if (raw != null && raw.isNotEmpty) return raw;
    final active = locations.activeId.trim();
    if (active.isNotEmpty) return active;
    return LocationProfile.defaultId;
  }

  factory ConfigurationSnapshot.defaults({int version = 1}) {
    return ConfigurationSnapshot(
      configurationVersion: version,
      restaurant: RestaurantConfiguration.defaults(),
      branding: BrandingConfiguration.defaults(),
      features: FeatureConfiguration.defaults(),
      entities: EntityConfiguration.defaults(),
      workflow: WorkflowConfiguration.defaults(),
      dashboard: DashboardConfiguration.defaults(),
      receipt: ReceiptConfiguration.defaults(),
      waiter: WaiterConfiguration.defaults(),
      counter: CounterConfiguration.defaults(),
      printers: PrinterPreferences.defaults(),
      quikot: QuikotDevicePreferences.defaults(),
      locations: LocationsConfiguration.defaults(),
      locationId: LocationProfile.defaultId,
      updatedAt: DateTime.now(),
    );
  }

  ConfigurationSnapshot copyWith({
    int? configurationVersion,
    RestaurantConfiguration? restaurant,
    BrandingConfiguration? branding,
    FeatureConfiguration? features,
    EntityConfiguration? entities,
    WorkflowConfiguration? workflow,
    DashboardConfiguration? dashboard,
    ReceiptConfiguration? receipt,
    WaiterConfiguration? waiter,
    CounterConfiguration? counter,
    PrinterPreferences? printers,
    QuikotDevicePreferences? quikot,
    LocationsConfiguration? locations,
    LocationId? locationId,
    int? brandConfigurationVersion,
    int? locationConfigurationVersion,
    DateTime? updatedAt,
    bool clearLocationId = false,
    bool clearBrandConfigurationVersion = false,
    bool clearLocationConfigurationVersion = false,
  }) {
    return ConfigurationSnapshot(
      configurationVersion:
          configurationVersion ?? this.configurationVersion,
      restaurant: restaurant ?? this.restaurant,
      branding: branding ?? this.branding,
      features: features ?? this.features,
      entities: entities ?? this.entities,
      workflow: workflow ?? this.workflow,
      dashboard: dashboard ?? this.dashboard,
      receipt: receipt ?? this.receipt,
      waiter: waiter ?? this.waiter,
      counter: counter ?? this.counter,
      printers: printers ?? this.printers,
      quikot: quikot ?? this.quikot,
      locations: locations ?? this.locations,
      locationId: clearLocationId ? null : (locationId ?? this.locationId),
      brandConfigurationVersion: clearBrandConfigurationVersion
          ? null
          : (brandConfigurationVersion ?? this.brandConfigurationVersion),
      locationConfigurationVersion: clearLocationConfigurationVersion
          ? null
          : (locationConfigurationVersion ??
              this.locationConfigurationVersion),
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'configurationVersion': configurationVersion,
        'updatedAt': updatedAt?.millisecondsSinceEpoch,
        if (locationId != null) 'locationId': locationId,
        if (brandConfigurationVersion != null)
          'brandConfigurationVersion': brandConfigurationVersion,
        if (locationConfigurationVersion != null)
          'locationConfigurationVersion': locationConfigurationVersion,
        ConfigurationSectionKey.restaurant: restaurant.toJson(),
        ConfigurationSectionKey.branding: branding.toJson(),
        ConfigurationSectionKey.features: features.toJson(),
        ConfigurationSectionKey.entities: entities.toJson(),
        ConfigurationSectionKey.workflow: workflow.toJson(),
        ConfigurationSectionKey.dashboard: dashboard.toJson(),
        ConfigurationSectionKey.receipt: receipt.toJson(),
        ConfigurationSectionKey.waiter: waiter.toJson(),
        ConfigurationSectionKey.counter: counter.toJson(),
        ConfigurationSectionKey.printers: printers.toJson(),
        ConfigurationSectionKey.quikot: quikot.toJson(),
        ConfigurationSectionKey.locations: locations.toJson(),
      };

  factory ConfigurationSnapshot.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic> section(String key) {
      final raw = json[key];
      if (raw is Map<String, dynamic>) return raw;
      if (raw is Map) return Map<String, dynamic>.from(raw);
      return {};
    }

    final locationRaw = json['locationId']?.toString();
    return ConfigurationSnapshot(
      configurationVersion: json['configurationVersion'] as int? ?? 1,
      updatedAt: json['updatedAt'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(json['updatedAt'] as int),
      locationId: (locationRaw == null || locationRaw.isEmpty)
          ? null
          : locationRaw,
      brandConfigurationVersion:
          (json['brandConfigurationVersion'] as num?)?.toInt(),
      locationConfigurationVersion:
          (json['locationConfigurationVersion'] as num?)?.toInt(),
      restaurant: RestaurantConfiguration.fromJson(section('restaurant')),
      branding: BrandingConfiguration.fromJson(section('branding')),
      features: FeatureConfiguration.fromJson(section('features')),
      entities: EntityConfiguration.fromJson(section('entities')),
      workflow: WorkflowConfiguration.fromJson(section('workflow')),
      dashboard: DashboardConfiguration.fromJson(section('dashboard')),
      receipt: ReceiptConfiguration.fromJson(section('receipt')),
      waiter: WaiterConfiguration.fromJson(section('waiter')),
      counter: CounterConfiguration.fromJson(section('counter')),
      printers: PrinterPreferences.fromJson(section('printers')),
      quikot: QuikotDevicePreferences.fromJson(section('quikot')),
      locations: LocationsConfiguration.fromJson(section('locations')),
    );
  }
}
