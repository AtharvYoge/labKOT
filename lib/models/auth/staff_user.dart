import 'staff_role.dart';

/// Local staff account (master SQLite). PIN never stored in plaintext.
class StaffUser {
  const StaffUser({
    required this.userId,
    required this.displayName,
    required this.role,
    required this.pinHash,
    required this.pinSalt,
    this.isActive = true,
    this.createdAt,
    this.updatedAt,
  });

  final String userId;
  final String displayName;
  final StaffRole role;
  final String pinHash;
  final String pinSalt;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  StaffUser copyWith({
    String? displayName,
    StaffRole? role,
    String? pinHash,
    String? pinSalt,
    bool? isActive,
    DateTime? updatedAt,
  }) {
    return StaffUser(
      userId: userId,
      displayName: displayName ?? this.displayName,
      role: role ?? this.role,
      pinHash: pinHash ?? this.pinHash,
      pinSalt: pinSalt ?? this.pinSalt,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'displayName': displayName,
        'role': role.storageValue,
        'isActive': isActive,
        // Never expose hash/salt over LAN in me/login responses.
      };

  Map<String, Object?> toMap() => {
        'user_id': userId,
        'display_name': displayName,
        'role': role.storageValue,
        'pin_hash': pinHash,
        'pin_salt': pinSalt,
        'is_active': isActive ? 1 : 0,
        'created_at': createdAt?.millisecondsSinceEpoch,
        'updated_at': updatedAt?.millisecondsSinceEpoch,
      };

  factory StaffUser.fromMap(Map<String, Object?> map) {
    return StaffUser(
      userId: map['user_id']?.toString() ?? '',
      displayName: map['display_name']?.toString() ?? '',
      role: StaffRoleX.fromStorage(map['role']?.toString()),
      pinHash: map['pin_hash']?.toString() ?? '',
      pinSalt: map['pin_salt']?.toString() ?? '',
      isActive: (map['is_active'] as int?) != 0,
      createdAt: _ms(map['created_at']),
      updatedAt: _ms(map['updated_at']),
    );
  }

  static DateTime? _ms(Object? raw) {
    if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
    if (raw is num) return DateTime.fromMillisecondsSinceEpoch(raw.toInt());
    return null;
  }
}

/// Active staff session (token stored hashed in SQLite on master).
class StaffSession {
  const StaffSession({
    required this.sessionId,
    required this.userId,
    required this.role,
    required this.displayName,
    required this.token,
    required this.createdAt,
    required this.expiresAt,
    this.deviceLabel,
    this.appFlavor,
    this.revokedAt,
  });

  final String sessionId;
  final String userId;
  final StaffRole role;
  final String displayName;

  /// Opaque bearer token (plaintext only in memory / login response).
  final String token;

  final DateTime createdAt;
  final DateTime expiresAt;
  final String? deviceLabel;
  final String? appFlavor;
  final DateTime? revokedAt;

  bool get isExpired => DateTime.now().isAfter(expiresAt);
  bool get isRevoked => revokedAt != null;
  bool get isValid => !isExpired && !isRevoked;

  bool allows(StaffPermission permission) =>
      StaffPermissionCatalog.allows(role, permission);

  Map<String, dynamic> toPublicJson() => {
        'sessionId': sessionId,
        'userId': userId,
        'role': role.storageValue,
        'displayName': displayName,
        'token': token,
        'createdAt': createdAt.millisecondsSinceEpoch,
        'expiresAt': expiresAt.millisecondsSinceEpoch,
        if (deviceLabel != null) 'deviceLabel': deviceLabel,
        if (appFlavor != null) 'appFlavor': appFlavor,
      };

  factory StaffSession.fromPublicJson(Map<String, dynamic> json) {
    return StaffSession(
      sessionId: json['sessionId']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      role: StaffRoleX.fromStorage(json['role']?.toString()),
      displayName: json['displayName']?.toString() ?? '',
      token: json['token']?.toString() ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (json['createdAt'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch,
      ),
      expiresAt: DateTime.fromMillisecondsSinceEpoch(
        (json['expiresAt'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch,
      ),
      deviceLabel: json['deviceLabel']?.toString(),
      appFlavor: json['appFlavor']?.toString(),
    );
  }
}
