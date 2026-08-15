import '../../../models/hardware/quikot_device_types.dart';
import '../../../models/hardware/quikot_protocol.dart';
import 'quikot_device_adapter.dart';

/// Shared stub QuiKOT adapter — accepts protocol messages in memory.
///
/// Subclasses specialize [transport] / [capabilities]; none open sockets.
class StubQuikotDeviceAdapter implements QuikotDeviceAdapter {
  StubQuikotDeviceAdapter({
    required this.id,
    required this.displayName,
    required this.transport,
    this.online = true,
    QuikotDeviceCapabilities? capabilities,
    this._connectDelay = const Duration(milliseconds: 8),
  }) : _capabilities = capabilities ??
            const QuikotDeviceCapabilities(
              supportsButtons: true,
              supportsLeds: true,
              supportsBuzzer: true,
              supportsHeartbeat: true,
              buttonCount: 2,
              isStub: true,
              firmwareLabel: 'sim-esp32',
            );

  @override
  final String id;

  @override
  final String displayName;

  @override
  final QuikotTransportKind transport;

  /// When false, [connect] ends in [QuikotConnectionState.error].
  bool online;

  final QuikotDeviceCapabilities _capabilities;
  final Duration _connectDelay;

  QuikotConnectionState _connectionState = QuikotConnectionState.disconnected;
  QuikotPairingState _pairingState = QuikotPairingState.unpaired;
  String? _pairingToken;
  final List<QuikotProtocolMessage> _sent = [];
  final List<QuikotProtocolMessage> _events = [];
  final List<QuikotProtocolMessage> _heartbeats = [];
  bool _failNextSend = false;
  String? _lastError;
  int _sendCount = 0;
  DateTime? _connectedAt;

  /// Simulated LED / alert payload last applied by a command.
  Map<String, dynamic> lastLedState = const {};

  @override
  QuikotConnectionState get connectionState => _connectionState;

  @override
  QuikotDeviceCapabilities get capabilities => _capabilities;

  @override
  QuikotPairingState get pairingState => _pairingState;

  String? get pairingToken => _pairingToken;

  int get sendCount => _sendCount;

  List<QuikotProtocolMessage> get sentMessages =>
      List.unmodifiable(_sent);

  List<QuikotProtocolMessage> get heartbeats =>
      List.unmodifiable(_heartbeats);

  @override
  List<QuikotProtocolMessage> get recentEvents =>
      List.unmodifiable(_events);

  String? get lastError => _lastError;

  /// Test helper — next [send] rejects once.
  void failNextSend([bool value = true]) => _failNextSend = value;

  /// Test helper — flip online for reconnect / offline→online scenarios.
  void setOnlineForTesting(bool value) => online = value;

  @override
  Future<void> connect() async {
    if (_connectionState == QuikotConnectionState.connected) return;
    _connectionState = QuikotConnectionState.connecting;
    _lastError = null;
    await Future<void>.delayed(_connectDelay);
    if (!online) {
      _connectionState = QuikotConnectionState.error;
      _lastError = 'Stub ${transport.label} QuiKOT adapter offline';
      throw StateError(_lastError!);
    }
    _connectionState = QuikotConnectionState.connected;
    _connectedAt = DateTime.now();
  }

  @override
  Future<void> disconnect() async {
    if (_connectionState == QuikotConnectionState.disconnected) return;
    _connectionState = QuikotConnectionState.disconnecting;
    await Future<void>.delayed(const Duration(milliseconds: 4));
    _connectionState = QuikotConnectionState.disconnected;
    _connectedAt = null;
    _lastError = null;
  }

  @override
  Future<String> pair({String? existingToken}) async {
    if (_connectionState != QuikotConnectionState.connected) {
      await connect();
    }
    _pairingState = QuikotPairingState.pairing;
    await Future<void>.delayed(const Duration(milliseconds: 4));
    _pairingToken = existingToken ??
        'pair-$id-${DateTime.now().millisecondsSinceEpoch}';
    _pairingState = QuikotPairingState.paired;
    return _pairingToken!;
  }

  @override
  Future<void> unpair() async {
    _pairingState = QuikotPairingState.revoked;
    _pairingToken = null;
    await Future<void>.delayed(Duration.zero);
    _pairingState = QuikotPairingState.unpaired;
  }

  @override
  Future<QuikotDeliveryResult> send(QuikotProtocolMessage message) async {
    if (_connectionState != QuikotConnectionState.connected) {
      return QuikotDeliveryResult(
        accepted: false,
        wasStub: true,
        message: 'Not connected (${_connectionState.label})',
      );
    }
    if (_failNextSend) {
      _failNextSend = false;
      _lastError = 'Stub QuiKOT send rejected';
      return QuikotDeliveryResult(
        accepted: false,
        wasStub: true,
        message: _lastError,
      );
    }

    _sent.add(message);
    _sendCount++;

    switch (message.kind) {
      case QuikotMessageKind.command:
        if (message.action == QuikotCommandAction.setLed ||
            message.action == QuikotCommandAction.ticketAlert) {
          lastLedState = Map<String, dynamic>.from(message.payload);
        } else if (message.action == QuikotCommandAction.clearLed ||
            message.action == QuikotCommandAction.clearAlert) {
          lastLedState = const {};
        }
      case QuikotMessageKind.stateSync:
        lastLedState = {
          ...lastLedState,
          'syncedAt': message.timestamp.millisecondsSinceEpoch,
          'state': message.payload,
        };
      case QuikotMessageKind.heartbeat:
        _heartbeats.add(message);
      case QuikotMessageKind.pair:
      case QuikotMessageKind.unpair:
      case QuikotMessageKind.event:
      case QuikotMessageKind.ack:
        break;
    }

    final ackId = 'ack-${message.id}';
    return QuikotDeliveryResult(
      accepted: true,
      wasStub: true,
      message: 'Accepted by stub ${transport.label} QuiKOT adapter',
      ackId: ackId,
    );
  }

  /// Simulate a physical button / local event from the ESP32 stub.
  Future<QuikotProtocolMessage> simulateDeviceEvent({
    required String action,
    Map<String, dynamic> payload = const {},
  }) async {
    final event = QuikotProtocolMessage.event(
      deviceId: id,
      action: action,
      payload: payload,
    );
    _events.add(event);
    return event;
  }

  /// Emit a stub heartbeat (as if the MCU polled in).
  Future<QuikotProtocolMessage> simulateHeartbeat({
    int? uptimeMs,
    int? rssi,
  }) async {
    final connectedFor = _connectedAt == null
        ? 0
        : DateTime.now().difference(_connectedAt!).inMilliseconds;
    final message = QuikotProtocolMessage.heartbeat(
      deviceId: id,
      uptimeMs: uptimeMs ?? connectedFor,
      rssi: rssi ?? -55,
      firmwareLabel: _capabilities.firmwareLabel,
    );
    _heartbeats.add(message);
    return message;
  }

  @override
  Future<QuikotDeviceStatus> probeStatus() async {
    if (!online) return QuikotDeviceStatus.offline;
    return switch (_connectionState) {
      QuikotConnectionState.connected => QuikotDeviceStatus.online,
      QuikotConnectionState.error => QuikotDeviceStatus.error,
      QuikotConnectionState.connecting ||
      QuikotConnectionState.disconnecting =>
        QuikotDeviceStatus.busy,
      QuikotConnectionState.disconnected => QuikotDeviceStatus.unknown,
    };
  }
}

/// Simulated ESP32 QuiKOT device — primary H0 mock for Step 7.6.
class SimulatedEsp32QuikotAdapter extends StubQuikotDeviceAdapter {
  SimulatedEsp32QuikotAdapter({
    required super.id,
    required super.displayName,
    super.online,
    int buttonCount = 2,
    bool supportsBuzzer = true,
    bool supportsDisplay = false,
  }) : super(
          transport: QuikotTransportKind.simulated,
          capabilities: QuikotDeviceCapabilities(
            supportsButtons: true,
            supportsLeds: true,
            supportsBuzzer: supportsBuzzer,
            supportsHeartbeat: true,
            supportsDisplay: supportsDisplay,
            buttonCount: buttonCount,
            isStub: true,
            firmwareLabel: 'sim-esp32-v0',
          ),
        );
}

/// LAN-labelled stub — no TCP sockets.
class StubLanQuikotAdapter extends StubQuikotDeviceAdapter {
  StubLanQuikotAdapter({
    required super.id,
    required super.displayName,
    super.online,
  }) : super(transport: QuikotTransportKind.lan);
}

/// BLE-labelled stub — no RFCOMM / BLE I/O.
class StubBleQuikotAdapter extends StubQuikotDeviceAdapter {
  StubBleQuikotAdapter({
    required super.id,
    required super.displayName,
    super.online,
  }) : super(transport: QuikotTransportKind.ble);
}

/// MQTT-labelled stub — no broker connection.
class StubMqttQuikotAdapter extends StubQuikotDeviceAdapter {
  StubMqttQuikotAdapter({
    required super.id,
    required super.displayName,
    super.online,
  }) : super(transport: QuikotTransportKind.mqtt);
}
