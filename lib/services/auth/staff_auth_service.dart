import 'package:flutter/foundation.dart';

import '../../models/auth/staff_role.dart';
import '../../models/auth/staff_user.dart';
import '../configuration/configuration_service.dart';
import '../database/staff_repository.dart';
import 'auth_session_service.dart';
import 'pin_hasher.dart';

/// Master-side staff login / roster (SQLite). Clients use HTTP login instead.
class StaffAuthService {
  StaffAuthService({
    StaffRepository? repository,
    AuthSessionService? sessions,
    ConfigurationService? configuration,
    this.sessionTtl = const Duration(hours: 12),
  }) : _repository = repository ?? StaffRepository(),
       _sessions = sessions ?? AuthSessionService.instance,
       _configuration = configuration ?? ConfigurationService.instance;

  static final StaffAuthService instance = StaffAuthService();

  final StaffRepository _repository;
  final AuthSessionService _sessions;
  final ConfigurationService _configuration;
  final Duration sessionTtl;

  bool get staffAuthEnabled => _configuration.features.isEnabled('staffAuth');

  /// Seeds a bootstrap owner when the roster is empty (offline first-run).
  Future<StaffUser> ensureBootstrapOwner({
    String displayName = 'Owner',
    String pin = '1234',
  }) async {
    final count = await _repository.countUsers();
    if (count > 0) {
      final users = await _repository.listUsers();
      return users.firstWhere(
        (u) => u.role == StaffRole.owner,
        orElse: () => users.first,
      );
    }
    return _repository.createUser(
      userId: 'staff_owner',
      displayName: displayName,
      role: StaffRole.owner,
      pin: pin,
    );
  }

  Future<List<StaffUser>> listUsers() => _repository.listUsers();

  Future<StaffUser> createUser({
    required String displayName,
    required StaffRole role,
    required String pin,
    String? userId,
  }) {
    final id =
        userId ??
        'staff_${DateTime.now().millisecondsSinceEpoch}_'
            '${PinHasher.newSalt(bytes: 4)}';
    return _repository.createUser(
      userId: id,
      displayName: displayName,
      role: role,
      pin: pin,
    );
  }

  Future<void> setUserActive(String userId, bool active) =>
      _repository.setActive(userId, active);

  Future<void> updatePin(String userId, String pin) =>
      _repository.updatePin(userId, pin);

  /// Local master login — validates PIN against SQLite roster.
  Future<StaffSession> loginWithPin({
    required String pin,
    String? deviceLabel,
    String? appFlavor,
  }) async {
    final user = await _repository.findByPin(pin);
    if (user == null || !user.isActive) {
      throw StateError('Invalid PIN');
    }
    return _openSession(
      user: user,
      deviceLabel: deviceLabel,
      appFlavor: appFlavor,
    );
  }

  /// Validates a bearer token (master HTTP guard).
  Future<StaffSession?> resolveToken(String token) async {
    final row = await _repository.findSessionByToken(token);
    if (row == null || !row.isValid) return null;
    final user = await _repository.findById(row.userId);
    if (user == null || !user.isActive) return null;
    return StaffSession(
      sessionId: row.sessionId,
      userId: user.userId,
      role: row.role,
      displayName: user.displayName,
      token: token,
      createdAt: row.createdAt,
      expiresAt: row.expiresAt,
      deviceLabel: row.deviceLabel,
      appFlavor: row.appFlavor,
    );
  }

  Future<void> logout({String? token}) async {
    final t = token ?? _sessions.bearerToken;
    if (t != null && t.isNotEmpty) {
      await _repository.revokeToken(t);
    }
    _sessions.clear();
  }

  /// Apply a session from remote login response into memory.
  void applyRemoteSession(StaffSession session) {
    _sessions.setSession(session);
  }

  Future<StaffSession> _openSession({
    required StaffUser user,
    String? deviceLabel,
    String? appFlavor,
  }) async {
    final now = DateTime.now();
    final sessionId =
        'sess_${now.millisecondsSinceEpoch}_'
        '${PinHasher.newSalt(bytes: 4)}';
    final token = PinHasher.newToken();
    final expires = now.add(sessionTtl);
    await _repository.insertSession(
      sessionId: sessionId,
      userId: user.userId,
      role: user.role,
      token: token,
      createdAt: now,
      expiresAt: expires,
      deviceLabel: deviceLabel,
      appFlavor: appFlavor,
    );
    final session = StaffSession(
      sessionId: sessionId,
      userId: user.userId,
      role: user.role,
      displayName: user.displayName,
      token: token,
      createdAt: now,
      expiresAt: expires,
      deviceLabel: deviceLabel,
      appFlavor: appFlavor,
    );
    _sessions.setSession(session);
    return session;
  }

  @visibleForTesting
  Future<void> resetForTesting() async {
    await logout();
  }
}
