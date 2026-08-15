import 'package:flutter/foundation.dart';

import '../../models/auth/staff_role.dart';
import '../../models/auth/staff_user.dart';
import '../configuration/configuration_service.dart';

/// In-memory staff session for the current app process.
///
/// When `staffAuth` is off, [allows] always returns true (today's open LAN).
class AuthSessionService extends ChangeNotifier {
  AuthSessionService._();
  static final AuthSessionService instance = AuthSessionService._();

  StaffSession? _session;
  ConfigurationService _configuration = ConfigurationService.instance;

  StaffSession? get session => _session;
  bool get isSignedIn => _session != null && _session!.isValid;
  String? get bearerToken => _session?.token;
  StaffRole? get role => _session?.role;
  String? get displayName => _session?.displayName;

  bool get staffAuthEnabled => _configuration.features.isEnabled('staffAuth');

  /// True when UI/API must demand a signed-in session.
  bool get requiresAuth => staffAuthEnabled;

  @visibleForTesting
  void useConfiguration(ConfigurationService configuration) {
    _configuration = configuration;
  }

  void setSession(StaffSession? session) {
    _session = session;
    notifyListeners();
  }

  void clear() {
    _session = null;
    notifyListeners();
  }

  /// Permission check — open access when staffAuth is disabled.
  bool allows(StaffPermission permission) {
    if (!staffAuthEnabled) return true;
    final current = _session;
    if (current == null || !current.isValid) return false;
    return current.allows(permission);
  }

  bool get needsLogin => staffAuthEnabled && !isSignedIn;

  @visibleForTesting
  void resetForTesting() {
    _session = null;
    _configuration = ConfigurationService.instance;
  }
}
