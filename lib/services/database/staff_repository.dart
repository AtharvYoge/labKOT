import 'package:sqflite/sqflite.dart';

import '../../models/auth/staff_role.dart';
import '../../models/auth/staff_user.dart';
import 'database_service.dart';
import '../auth/pin_hasher.dart';

/// Persistence for staff users + sessions on the billing master.
class StaffRepository {
  Future<DatabaseExecutor> _db() async => DatabaseService.instance.database;

  Future<int> countUsers() async {
    final db = await _db();
    final rows = await db.rawQuery('SELECT COUNT(*) AS c FROM staff_users');
    return (rows.first['c'] as int?) ?? 0;
  }

  Future<List<StaffUser>> listUsers({bool activeOnly = false}) async {
    final db = await _db();
    final rows = await db.query(
      'staff_users',
      where: activeOnly ? 'is_active = 1' : null,
      orderBy: 'display_name ASC',
    );
    return rows.map((r) => StaffUser.fromMap(r)).toList();
  }

  Future<StaffUser?> findById(String userId) async {
    final db = await _db();
    final rows = await db.query(
      'staff_users',
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return StaffUser.fromMap(rows.first);
  }

  Future<StaffUser> upsertUser(StaffUser user) async {
    final db = await _db();
    final now = DateTime.now().millisecondsSinceEpoch;
    final map = user.toMap();
    map['updated_at'] = now;
    map['created_at'] ??= now;
    await db.insert(
      'staff_users',
      map,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return (await findById(user.userId))!;
  }

  Future<StaffUser> createUser({
    required String userId,
    required String displayName,
    required StaffRole role,
    required String pin,
  }) async {
    final salt = PinHasher.newSalt();
    final hash = PinHasher.hashPin(pin, salt);
    final now = DateTime.now();
    return upsertUser(
      StaffUser(
        userId: userId,
        displayName: displayName.trim(),
        role: role,
        pinHash: hash,
        pinSalt: salt,
        isActive: true,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<void> setActive(String userId, bool active) async {
    final db = await _db();
    await db.update(
      'staff_users',
      {
        'is_active': active ? 1 : 0,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'user_id = ?',
      whereArgs: [userId],
    );
  }

  Future<void> updatePin(String userId, String pin) async {
    final salt = PinHasher.newSalt();
    final hash = PinHasher.hashPin(pin, salt);
    final db = await _db();
    await db.update(
      'staff_users',
      {
        'pin_hash': hash,
        'pin_salt': salt,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'user_id = ?',
      whereArgs: [userId],
    );
  }

  /// Find active users whose PIN matches (small roster — OK offline).
  Future<StaffUser?> findByPin(String pin) async {
    final users = await listUsers(activeOnly: true);
    for (final user in users) {
      if (PinHasher.verifyPin(
        pin: pin,
        salt: user.pinSalt,
        expectedHash: user.pinHash,
      )) {
        return user;
      }
    }
    return null;
  }

  Future<StaffSessionRow> insertSession({
    required String sessionId,
    required String userId,
    required StaffRole role,
    required String token,
    required DateTime createdAt,
    required DateTime expiresAt,
    String? deviceLabel,
    String? appFlavor,
  }) async {
    final db = await _db();
    final tokenHash = PinHasher.hashToken(token);
    await db.insert('staff_sessions', {
      'session_id': sessionId,
      'user_id': userId,
      'device_label': deviceLabel,
      'app_flavor': appFlavor,
      'role_snapshot': role.storageValue,
      'token_hash': tokenHash,
      'created_at': createdAt.millisecondsSinceEpoch,
      'expires_at': expiresAt.millisecondsSinceEpoch,
      'revoked_at': null,
    });
    return StaffSessionRow(
      sessionId: sessionId,
      userId: userId,
      role: role,
      tokenHash: tokenHash,
      createdAt: createdAt,
      expiresAt: expiresAt,
      deviceLabel: deviceLabel,
      appFlavor: appFlavor,
    );
  }

  Future<StaffSessionRow?> findSessionByToken(String token) async {
    final db = await _db();
    final tokenHash = PinHasher.hashToken(token);
    final rows = await db.query(
      'staff_sessions',
      where: 'token_hash = ? AND revoked_at IS NULL',
      whereArgs: [tokenHash],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return StaffSessionRow.fromMap(rows.first);
  }

  Future<void> revokeSession(String sessionId) async {
    final db = await _db();
    await db.update(
      'staff_sessions',
      {'revoked_at': DateTime.now().millisecondsSinceEpoch},
      where: 'session_id = ?',
      whereArgs: [sessionId],
    );
  }

  Future<void> revokeToken(String token) async {
    final row = await findSessionByToken(token);
    if (row == null) return;
    await revokeSession(row.sessionId);
  }
}

class StaffSessionRow {
  const StaffSessionRow({
    required this.sessionId,
    required this.userId,
    required this.role,
    required this.tokenHash,
    required this.createdAt,
    required this.expiresAt,
    this.deviceLabel,
    this.appFlavor,
    this.revokedAt,
  });

  final String sessionId;
  final String userId;
  final StaffRole role;
  final String tokenHash;
  final DateTime createdAt;
  final DateTime expiresAt;
  final String? deviceLabel;
  final String? appFlavor;
  final DateTime? revokedAt;

  bool get isExpired => DateTime.now().isAfter(expiresAt);
  bool get isValid => revokedAt == null && !isExpired;

  factory StaffSessionRow.fromMap(Map<String, Object?> map) {
    return StaffSessionRow(
      sessionId: map['session_id']?.toString() ?? '',
      userId: map['user_id']?.toString() ?? '',
      role: StaffRoleX.fromStorage(map['role_snapshot']?.toString()),
      tokenHash: map['token_hash']?.toString() ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num?)?.toInt() ?? 0,
      ),
      expiresAt: DateTime.fromMillisecondsSinceEpoch(
        (map['expires_at'] as num?)?.toInt() ?? 0,
      ),
      deviceLabel: map['device_label']?.toString(),
      appFlavor: map['app_flavor']?.toString(),
      revokedAt: map['revoked_at'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              (map['revoked_at'] as num).toInt(),
            ),
    );
  }
}
