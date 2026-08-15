import 'dart:convert';

/// Local license entitlement snapshot (offline-first hooks).
///
/// Does not contact a license server. Commercial activation can later replace
/// [LicenseService] persistence without changing OrderService / Runtime.
enum LicenseStatus {
  /// No key entered — open when commercialLicensing is off.
  unlicensed,

  /// Key present and fingerprint valid for this install.
  active,

  /// Key present but failed local validation.
  invalid,

  /// Optional future: clock / term expired.
  expired,
}

class LicenseEntitlement {
  const LicenseEntitlement({
    required this.status,
    this.licenseKeyMasked,
    this.fingerprint,
    this.plan = 'standard',
    this.activatedAt,
    this.expiresAt,
    this.seatLimit = 3,
    this.notes,
  });

  final LicenseStatus status;
  final String? licenseKeyMasked;
  final String? fingerprint;
  final String plan;
  final DateTime? activatedAt;
  final DateTime? expiresAt;
  final int seatLimit;
  final String? notes;

  bool get isActive => status == LicenseStatus.active;

  factory LicenseEntitlement.unlicensed() => const LicenseEntitlement(
        status: LicenseStatus.unlicensed,
        plan: 'standard',
      );

  Map<String, dynamic> toJson() => {
        'status': status.name,
        'licenseKeyMasked': licenseKeyMasked,
        'fingerprint': fingerprint,
        'plan': plan,
        'activatedAt': activatedAt?.millisecondsSinceEpoch,
        'expiresAt': expiresAt?.millisecondsSinceEpoch,
        'seatLimit': seatLimit,
        'notes': notes,
      };

  factory LicenseEntitlement.fromJson(Map<String, dynamic> json) {
    return LicenseEntitlement(
      status: LicenseStatus.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => LicenseStatus.unlicensed,
      ),
      licenseKeyMasked: json['licenseKeyMasked']?.toString(),
      fingerprint: json['fingerprint']?.toString(),
      plan: json['plan']?.toString() ?? 'standard',
      activatedAt: _ms(json['activatedAt']),
      expiresAt: _ms(json['expiresAt']),
      seatLimit: (json['seatLimit'] as num?)?.toInt() ?? 3,
      notes: json['notes']?.toString(),
    );
  }

  static DateTime? _ms(Object? raw) {
    final n = (raw as num?)?.toInt();
    if (n == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(n);
  }
}

/// First-run onboarding checklist for the billing master.
class OnboardingProgress {
  const OnboardingProgress({
    required this.completed,
    required this.skipped,
    required this.restaurantNamed,
    required this.lanNoted,
    required this.featuresReviewed,
    this.completedAt,
  });

  final bool completed;
  final bool skipped;
  final bool restaurantNamed;
  final bool lanNoted;
  final bool featuresReviewed;
  final DateTime? completedAt;

  bool get isDone => completed || skipped;

  factory OnboardingProgress.fresh() => const OnboardingProgress(
        completed: false,
        skipped: false,
        restaurantNamed: false,
        lanNoted: false,
        featuresReviewed: false,
      );

  OnboardingProgress copyWith({
    bool? completed,
    bool? skipped,
    bool? restaurantNamed,
    bool? lanNoted,
    bool? featuresReviewed,
    DateTime? completedAt,
  }) {
    return OnboardingProgress(
      completed: completed ?? this.completed,
      skipped: skipped ?? this.skipped,
      restaurantNamed: restaurantNamed ?? this.restaurantNamed,
      lanNoted: lanNoted ?? this.lanNoted,
      featuresReviewed: featuresReviewed ?? this.featuresReviewed,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'completed': completed,
        'skipped': skipped,
        'restaurantNamed': restaurantNamed,
        'lanNoted': lanNoted,
        'featuresReviewed': featuresReviewed,
        'completedAt': completedAt?.millisecondsSinceEpoch,
      };

  factory OnboardingProgress.fromJson(Map<String, dynamic> json) {
    return OnboardingProgress(
      completed: json['completed'] == true,
      skipped: json['skipped'] == true,
      restaurantNamed: json['restaurantNamed'] == true,
      lanNoted: json['lanNoted'] == true,
      featuresReviewed: json['featuresReviewed'] == true,
      completedAt: LicenseEntitlement._ms(json['completedAt']),
    );
  }
}

/// Aggregated support / field-diagnostics bag (read-only).
class ReleaseDiagnosticsSnapshot {
  const ReleaseDiagnosticsSnapshot({
    required this.asOf,
    required this.release,
    required this.license,
    required this.onboarding,
    required this.platform,
    required this.configurationVersion,
    required this.dbVersion,
    required this.featureFlags,
    required this.checks,
    this.fleetSummary,
    this.serverRunning,
    this.websocketClients,
    this.locationId,
  });

  final DateTime asOf;
  final Map<String, dynamic> release;
  final LicenseEntitlement license;
  final OnboardingProgress onboarding;
  final String platform;
  final int configurationVersion;
  final int dbVersion;
  final Map<String, bool> featureFlags;
  final List<ReleaseCheckResult> checks;
  final String? fleetSummary;
  final bool? serverRunning;
  final int? websocketClients;
  final String? locationId;

  Map<String, dynamic> toJson() => {
        'asOf': asOf.millisecondsSinceEpoch,
        'release': release,
        'license': license.toJson(),
        'onboarding': onboarding.toJson(),
        'platform': platform,
        'configurationVersion': configurationVersion,
        'dbVersion': dbVersion,
        'featureFlags': featureFlags,
        'checks': [for (final c in checks) c.toJson()],
        if (fleetSummary != null) 'fleetSummary': fleetSummary,
        if (serverRunning != null) 'serverRunning': serverRunning,
        if (websocketClients != null) 'websocketClients': websocketClients,
        if (locationId != null) 'locationId': locationId,
      };

  String toPrettyJson() => const JsonEncoder.withIndent('  ').convert(toJson());
}

enum ReleaseCheckSeverity { pass, warn, fail }

class ReleaseCheckResult {
  const ReleaseCheckResult({
    required this.id,
    required this.title,
    required this.severity,
    required this.detail,
  });

  final String id;
  final String title;
  final ReleaseCheckSeverity severity;
  final String detail;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'severity': severity.name,
        'detail': detail,
      };
}
