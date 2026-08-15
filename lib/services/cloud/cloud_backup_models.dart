import '../../models/configuration/configuration_snapshot.dart';

/// Outbox row kinds for [CloudBackupOutboxRepository].
abstract final class CloudBackupKind {
  static const configuration = 'configuration';
  static const sale = 'sale';
}

/// Remote head of the backed-up configuration (conflict gate).
class CloudConfigHead {
  const CloudConfigHead({
    required this.configurationVersion,
    this.updatedAt,
    this.deviceId,
    this.locationId,
  });

  final int configurationVersion;
  final DateTime? updatedAt;
  final String? deviceId;

  /// Site this head belongs to (`null` = legacy single-site).
  final String? locationId;
}

/// Versioned configuration envelope for conflict-safe cloud PUT.
class CloudConfigEnvelope {
  const CloudConfigEnvelope({
    required this.deviceId,
    required this.snapshot,
    required this.uploadedAt,
    this.locationId,
  });

  final String deviceId;
  final ConfigurationSnapshot snapshot;
  final DateTime uploadedAt;

  /// Site scope for multi-location backups (defaults to snapshot location).
  final String? locationId;

  int get configurationVersion => snapshot.configurationVersion;

  String get effectiveLocationId =>
      locationId ?? snapshot.effectiveLocationId;

  Map<String, dynamic> toJson() => {
        'kind': CloudBackupKind.configuration,
        'deviceId': deviceId,
        'locationId': effectiveLocationId,
        'configurationVersion': configurationVersion,
        'updatedAt': uploadedAt.millisecondsSinceEpoch,
        'snapshot': snapshot.toJson(),
      };

  factory CloudConfigEnvelope.fromJson(Map<String, dynamic> json) {
    final snapRaw = json['snapshot'];
    final snapshot = snapRaw is Map<String, dynamic>
        ? ConfigurationSnapshot.fromJson(snapRaw)
        : ConfigurationSnapshot.fromJson(
            Map<String, dynamic>.from(snapRaw as Map),
          );
    final locationRaw = json['locationId']?.toString();
    return CloudConfigEnvelope(
      deviceId: json['deviceId']?.toString() ?? '',
      snapshot: snapshot,
      locationId: (locationRaw == null || locationRaw.isEmpty)
          ? snapshot.locationId
          : locationRaw,
      uploadedAt: DateTime.fromMillisecondsSinceEpoch(
        (json['updatedAt'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }
}

/// Session status for Studio / diagnostics (separate from LAN NetworkSyncStatus).
class CloudBackupStatus {
  const CloudBackupStatus({
    this.enabled = false,
    this.running = false,
    this.pendingCount = 0,
    this.lastSuccessAt,
    this.lastError,
    this.lastConfigVersionUploaded,
    this.deviceId,
    this.endpointConfigured = false,
  });

  final bool enabled;
  final bool running;
  final int pendingCount;
  final DateTime? lastSuccessAt;
  final String? lastError;
  final int? lastConfigVersionUploaded;
  final String? deviceId;
  final bool endpointConfigured;

  CloudBackupStatus copyWith({
    bool? enabled,
    bool? running,
    int? pendingCount,
    DateTime? lastSuccessAt,
    String? lastError,
    int? lastConfigVersionUploaded,
    String? deviceId,
    bool? endpointConfigured,
    bool clearLastError = false,
  }) {
    return CloudBackupStatus(
      enabled: enabled ?? this.enabled,
      running: running ?? this.running,
      pendingCount: pendingCount ?? this.pendingCount,
      lastSuccessAt: lastSuccessAt ?? this.lastSuccessAt,
      lastError: clearLastError ? null : (lastError ?? this.lastError),
      lastConfigVersionUploaded:
          lastConfigVersionUploaded ?? this.lastConfigVersionUploaded,
      deviceId: deviceId ?? this.deviceId,
      endpointConfigured: endpointConfigured ?? this.endpointConfigured,
    );
  }

  Map<String, Object?> toDiagnostics() => {
        'enabled': enabled,
        'running': running,
        'pendingCount': pendingCount,
        'lastSuccessAt': lastSuccessAt?.toIso8601String(),
        'lastError': lastError,
        'lastConfigVersionUploaded': lastConfigVersionUploaded,
        'deviceId': deviceId,
        'endpointConfigured': endpointConfigured,
      };
}

/// Pending outbox row.
class CloudBackupOutboxRow {
  const CloudBackupOutboxRow({
    required this.id,
    required this.kind,
    required this.payloadJson,
    required this.createdAt,
    this.payloadHash,
    this.attempts = 0,
    this.lastError,
    this.ackedAt,
  });

  final String id;
  final String kind;
  final String payloadJson;
  final String? payloadHash;
  final DateTime createdAt;
  final int attempts;
  final String? lastError;
  final DateTime? ackedAt;

  bool get isPending => ackedAt == null;
}
