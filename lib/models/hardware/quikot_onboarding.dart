import '../../models/hardware/quikot_device_types.dart';

/// Result of [QuikotDeviceManagementService.verifyHealth].
class QuikotHealthReport {
  const QuikotHealthReport({
    required this.deviceId,
    required this.connected,
    required this.paired,
    required this.heartbeatOk,
    required this.commandOk,
    this.status = QuikotDeviceStatus.unknown,
    this.pairingState = QuikotPairingState.unpaired,
    this.heartbeat,
    this.ackId,
    this.message,
  });

  final String deviceId;
  final bool connected;
  final bool paired;
  final bool heartbeatOk;
  final bool commandOk;
  final QuikotDeviceStatus status;
  final QuikotPairingState pairingState;
  final QuikotHeartbeat? heartbeat;
  final String? ackId;
  final String? message;

  bool get isHealthy =>
      connected && paired && heartbeatOk && commandOk;

  List<String> get failingChecks {
    final out = <String>[];
    if (!connected) out.add('connect');
    if (!paired) out.add('pair');
    if (!heartbeatOk) out.add('heartbeat');
    if (!commandOk) out.add('command');
    return out;
  }
}

/// Outcome of the discover → pair → role → rename → health onboarding path.
class QuikotOnboardingResult {
  const QuikotOnboardingResult({
    required this.device,
    required this.paired,
    this.health,
    this.message,
  });

  final SavedQuikotDevice device;
  final bool paired;
  final QuikotHealthReport? health;
  final String? message;

  bool get succeeded =>
      paired && (health == null || health!.isHealthy);
}
