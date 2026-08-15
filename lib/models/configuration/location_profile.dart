/// Stable location identity for multi-site config sync.
///
/// Operational orders/tables/kitchen/billing stay local per site — this id only
/// tags configuration and cloud envelopes. Null / `'default'` = single-site mode.
typedef LocationId = String;

/// One physical restaurant site in a multi-location deployment.
class LocationProfile {
  const LocationProfile({
    required this.id,
    required this.displayName,
    this.brandId,
    this.timezone,
    this.isActive = true,
  });

  /// Stable id (e.g. `loc_bandra`). Use [defaultId] for single-site installs.
  final LocationId id;

  final String displayName;

  /// Optional brand / tenant grouping for shared branding pulls.
  final String? brandId;

  /// Optional IANA timezone override (falls back to restaurant config).
  final String? timezone;

  final bool isActive;

  static const defaultId = 'default';

  factory LocationProfile.defaults() => const LocationProfile(
        id: defaultId,
        displayName: 'Default Location',
      );

  bool get isDefault => id == defaultId || id.trim().isEmpty;

  LocationProfile copyWith({
    LocationId? id,
    String? displayName,
    String? brandId,
    String? timezone,
    bool? isActive,
    bool clearBrandId = false,
    bool clearTimezone = false,
  }) {
    return LocationProfile(
      id: id ?? this.id,
      displayName: displayName ?? this.displayName,
      brandId: clearBrandId ? null : (brandId ?? this.brandId),
      timezone: clearTimezone ? null : (timezone ?? this.timezone),
      isActive: isActive ?? this.isActive,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'displayName': displayName,
        if (brandId != null) 'brandId': brandId,
        if (timezone != null) 'timezone': timezone,
        'isActive': isActive,
      };

  factory LocationProfile.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] ?? json['locationId'] ?? defaultId).toString();
    return LocationProfile(
      id: id.isEmpty ? defaultId : id,
      displayName: (json['displayName'] ?? json['name'] ?? id).toString(),
      brandId: json['brandId']?.toString(),
      timezone: json['timezone']?.toString(),
      isActive: json['isActive'] as bool? ?? true,
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! LocationProfile) return false;
    return other.id == id &&
        other.displayName == displayName &&
        other.brandId == brandId &&
        other.timezone == timezone &&
        other.isActive == isActive;
  }

  @override
  int get hashCode => Object.hash(id, displayName, brandId, timezone, isActive);
}

/// Which config sections belong to brand (shared) vs location (site-owned).
enum LocationSectionScope { brand, location, hardware }

/// Ownership matrix for [LocationConfigMerger] — printers/quikot never cross sites.
abstract final class LocationSectionOwnership {
  static LocationSectionScope scopeFor(String sectionKey) {
    switch (sectionKey) {
      case 'branding':
      case 'entities':
      case 'features':
      case 'dashboard':
      case 'receipt':
      case 'workflow':
        return LocationSectionScope.brand;
      case 'printers':
      case 'quikot':
        return LocationSectionScope.hardware;
      case 'restaurant':
      case 'waiter':
      case 'counter':
      default:
        return LocationSectionScope.location;
    }
  }

  static bool isBrandShared(String sectionKey) =>
      scopeFor(sectionKey) == LocationSectionScope.brand;

  static bool isHardwareLocal(String sectionKey) =>
      scopeFor(sectionKey) == LocationSectionScope.hardware;
}

/// Registry of known locations + the active bind for this device.
///
/// Persisted under [ConfigurationSectionKey.locations] when multi-location is on.
/// Single-site installs keep [profiles] empty / default only.
class LocationsConfiguration {
  const LocationsConfiguration({
    this.activeId = LocationProfile.defaultId,
    this.profiles = const [],
  });

  final LocationId activeId;
  final List<LocationProfile> profiles;

  factory LocationsConfiguration.defaults() => LocationsConfiguration(
        activeId: LocationProfile.defaultId,
        profiles: [LocationProfile.defaults()],
      );

  LocationProfile get activeProfile {
    for (final profile in profiles) {
      if (profile.id == activeId) return profile;
    }
    return profiles.isEmpty ? LocationProfile.defaults() : profiles.first;
  }

  LocationsConfiguration copyWith({
    LocationId? activeId,
    List<LocationProfile>? profiles,
  }) {
    return LocationsConfiguration(
      activeId: activeId ?? this.activeId,
      profiles: profiles ?? this.profiles,
    );
  }

  LocationsConfiguration upsert(LocationProfile profile) {
    final next = <LocationProfile>[
      for (final existing in profiles)
        if (existing.id != profile.id) existing,
      profile,
    ];
    return copyWith(profiles: next);
  }

  LocationsConfiguration bind(LocationId id) {
    final normalized = id.trim().isEmpty ? LocationProfile.defaultId : id.trim();
    final has = profiles.any((p) => p.id == normalized);
    final nextProfiles = has
        ? profiles
        : [
            ...profiles,
            LocationProfile(id: normalized, displayName: normalized),
          ];
    return LocationsConfiguration(
      activeId: normalized,
      profiles: nextProfiles.isEmpty
          ? [LocationProfile.defaults()]
          : nextProfiles,
    );
  }

  Map<String, dynamic> toJson() => {
        'activeId': activeId,
        'profiles': [for (final p in profiles) p.toJson()],
      };

  factory LocationsConfiguration.fromJson(Map<String, dynamic> json) {
    final defaults = LocationsConfiguration.defaults();
    final raw = json['profiles'];
    final profiles = <LocationProfile>[];
    if (raw is List) {
      for (final entry in raw) {
        if (entry is Map<String, dynamic>) {
          profiles.add(LocationProfile.fromJson(entry));
        } else if (entry is Map) {
          profiles.add(LocationProfile.fromJson(Map<String, dynamic>.from(entry)));
        }
      }
    }
    final active = (json['activeId'] ?? defaults.activeId).toString();
    return LocationsConfiguration(
      activeId: active.isEmpty ? LocationProfile.defaultId : active,
      profiles: profiles.isEmpty ? defaults.profiles : profiles,
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! LocationsConfiguration) return false;
    if (other.activeId != activeId) return false;
    if (other.profiles.length != profiles.length) return false;
    for (var i = 0; i < profiles.length; i++) {
      if (other.profiles[i] != profiles[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(activeId, Object.hashAll(profiles));
}
