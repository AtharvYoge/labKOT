import 'dart:io';

import '../../models/auth/staff_role.dart';
import '../../models/auth/staff_user.dart';
import '../configuration/configuration_service.dart';
import 'auth_session_service.dart';
import 'staff_auth_service.dart';

/// HTTP edge guard for optional staff auth.
///
/// When `staffAuth` is off, every check succeeds (legacy open LAN).
abstract final class AuthGuard {
  static const bearerPrefix = 'bearer ';
  static const sessionHeader = 'x-labkot-session';

  static bool get enabled =>
      ConfigurationService.instance.features.isEnabled('staffAuth');

  static String? extractToken(HttpRequest request) {
    final auth = request.headers.value(HttpHeaders.authorizationHeader);
    if (auth != null && auth.toLowerCase().startsWith(bearerPrefix)) {
      return auth.substring(bearerPrefix.length).trim();
    }
    final alt = request.headers.value(sessionHeader);
    if (alt != null && alt.trim().isNotEmpty) return alt.trim();
    return null;
  }

  /// Returns a valid session when auth is required, or null when auth is off.
  /// Throws [AuthDenied] when auth is on and the caller is unauthorized.
  static Future<StaffSession?> require(
    HttpRequest request,
    StaffPermission permission,
  ) async {
    if (!enabled) return null;
    final token = extractToken(request);
    if (token == null || token.isEmpty) {
      throw AuthDenied('Authentication required');
    }
    final session = await StaffAuthService.instance.resolveToken(token);
    if (session == null || !session.isValid) {
      throw AuthDenied('Invalid or expired session');
    }
    if (!session.allows(permission)) {
      throw AuthDenied('Permission denied: ${permission.name}');
    }
    return session;
  }

  /// Local in-process check (Counter payment / Studio).
  static void requireLocal(StaffPermission permission) {
    if (!AuthSessionService.instance.allows(permission)) {
      throw AuthDenied('Permission denied: ${permission.name}');
    }
  }
}

class AuthDenied implements Exception {
  AuthDenied(this.message);
  final String message;

  @override
  String toString() => message;
}
