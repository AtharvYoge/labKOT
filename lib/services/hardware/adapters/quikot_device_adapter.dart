import '../../../models/hardware/quikot_device_types.dart';
import '../../../models/hardware/quikot_protocol.dart';

/// Connection lifecycle for a [QuikotDeviceAdapter] (session-only).
enum QuikotConnectionState {
  disconnected,
  connecting,
  connected,
  disconnecting,
  error,
}

extension QuikotConnectionStateX on QuikotConnectionState {
  String get label => switch (this) {
        QuikotConnectionState.disconnected => 'Disconnected',
        QuikotConnectionState.connecting => 'Connecting',
        QuikotConnectionState.connected => 'Connected',
        QuikotConnectionState.disconnecting => 'Disconnecting',
        QuikotConnectionState.error => 'Error',
      };

  bool get isConnected => this == QuikotConnectionState.connected;
}

/// Transport-agnostic QuiKOT device sink / source.
///
/// Implementations own connection lifecycle, pairing hooks, heartbeat, and
/// protocol delivery. Step 7.6 ships simulated ESP32 adapters only — no
/// Wi‑Fi / BLE / MQTT sockets.
abstract class QuikotDeviceAdapter {
  String get id;
  String get displayName;
  QuikotTransportKind get transport;
  QuikotConnectionState get connectionState;
  QuikotDeviceCapabilities get capabilities;
  QuikotPairingState get pairingState;

  Future<void> connect();
  Future<void> disconnect();

  /// Begin stub pairing; returns an opaque token on success.
  Future<String> pair({String? existingToken});

  Future<void> unpair();

  /// Deliver a protocol envelope. Must not open real transports.
  Future<QuikotDeliveryResult> send(QuikotProtocolMessage message);

  /// Probe live status without requiring a prior [connect] (stubs may no-op).
  Future<QuikotDeviceStatus> probeStatus();

  /// Simulated / last inbound events observed on this adapter.
  List<QuikotProtocolMessage> get recentEvents;
}
