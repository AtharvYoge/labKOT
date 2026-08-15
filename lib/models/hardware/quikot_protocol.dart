import 'quikot_device_types.dart';

/// Transport-agnostic QuiKOT protocol message kinds (H0 paper protocol).
///
/// Framing is JSON-serializable maps only — no sockets, BLE, or MQTT I/O.
enum QuikotMessageKind {
  /// Master → device: LED / buzzer / display command.
  command,

  /// Device → master: button press or local action.
  event,

  /// Either direction: liveness probe.
  heartbeat,

  /// Master → device: begin / complete pairing.
  pair,

  /// Master → device: revoke pairing.
  unpair,

  /// Master → device: push operational state snapshot.
  stateSync,

  /// Device → master: ack for idempotent delivery.
  ack,
}

extension QuikotMessageKindX on QuikotMessageKind {
  String get wireValue => name;

  static QuikotMessageKind? tryParse(String? raw) {
    for (final value in QuikotMessageKind.values) {
      if (value.name == raw) return value;
    }
    return null;
  }
}

/// Known command action names (master → device).
abstract final class QuikotCommandAction {
  static const setLed = 'set_led';
  static const clearLed = 'clear_led';
  static const buzz = 'buzz';
  static const showText = 'show_text';
  static const ticketAlert = 'ticket_alert';
  static const clearAlert = 'clear_alert';
}

/// Known event action names (device → master).
abstract final class QuikotEventAction {
  static const callWaiter = 'call_waiter';
  static const bumpTicket = 'bump_ticket';
  static const managerAlert = 'manager_alert';
  static const ackTicket = 'ack_ticket';
}

/// Envelope for all QuiKOT protocol messages.
class QuikotProtocolMessage {
  const QuikotProtocolMessage({
    required this.id,
    required this.kind,
    required this.deviceId,
    required this.timestamp,
    this.action,
    this.payload = const {},
    this.correlationId,
  });

  final String id;
  final QuikotMessageKind kind;
  final String deviceId;
  final DateTime timestamp;
  final String? action;
  final Map<String, dynamic> payload;
  final String? correlationId;

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.wireValue,
        'deviceId': deviceId,
        'timestamp': timestamp.millisecondsSinceEpoch,
        'action': action,
        'payload': payload,
        'correlationId': correlationId,
      };

  factory QuikotProtocolMessage.fromJson(Map<String, dynamic> json) {
    final kind = QuikotMessageKindX.tryParse(json['kind']?.toString()) ??
        QuikotMessageKind.event;
    final rawPayload = json['payload'];
    final payload = rawPayload is Map<String, dynamic>
        ? rawPayload
        : rawPayload is Map
            ? Map<String, dynamic>.from(rawPayload)
            : <String, dynamic>{};
    return QuikotProtocolMessage(
      id: json['id']?.toString() ?? '',
      kind: kind,
      deviceId: json['deviceId']?.toString() ?? '',
      timestamp: json['timestamp'] == null
          ? DateTime.now()
          : DateTime.fromMillisecondsSinceEpoch(json['timestamp'] as int),
      action: json['action']?.toString(),
      payload: payload,
      correlationId: json['correlationId']?.toString(),
    );
  }

  static String nextId() =>
      'qk-${DateTime.now().microsecondsSinceEpoch}';

  factory QuikotProtocolMessage.command({
    required String deviceId,
    required String action,
    Map<String, dynamic> payload = const {},
    String? correlationId,
  }) {
    return QuikotProtocolMessage(
      id: nextId(),
      kind: QuikotMessageKind.command,
      deviceId: deviceId,
      timestamp: DateTime.now(),
      action: action,
      payload: payload,
      correlationId: correlationId,
    );
  }

  factory QuikotProtocolMessage.event({
    required String deviceId,
    required String action,
    Map<String, dynamic> payload = const {},
  }) {
    return QuikotProtocolMessage(
      id: nextId(),
      kind: QuikotMessageKind.event,
      deviceId: deviceId,
      timestamp: DateTime.now(),
      action: action,
      payload: payload,
    );
  }

  factory QuikotProtocolMessage.heartbeat({
    required String deviceId,
    int? uptimeMs,
    int? rssi,
    String? firmwareLabel,
  }) {
    return QuikotProtocolMessage(
      id: nextId(),
      kind: QuikotMessageKind.heartbeat,
      deviceId: deviceId,
      timestamp: DateTime.now(),
      payload: {
        if (uptimeMs != null) 'uptimeMs': uptimeMs,
        if (rssi != null) 'rssi': rssi,
        if (firmwareLabel != null) 'firmwareLabel': firmwareLabel,
      },
    );
  }

  factory QuikotProtocolMessage.stateSync({
    required String deviceId,
    required Map<String, dynamic> state,
  }) {
    return QuikotProtocolMessage(
      id: nextId(),
      kind: QuikotMessageKind.stateSync,
      deviceId: deviceId,
      timestamp: DateTime.now(),
      action: 'state_sync',
      payload: state,
    );
  }

  QuikotHeartbeat? asHeartbeat() {
    if (kind != QuikotMessageKind.heartbeat) return null;
    return QuikotHeartbeat(
      deviceId: deviceId,
      receivedAt: timestamp,
      uptimeMs: payload['uptimeMs'] as int?,
      rssi: payload['rssi'] as int?,
      firmwareLabel: payload['firmwareLabel']?.toString(),
    );
  }
}

/// Outcome of delivering a protocol message through an adapter.
class QuikotDeliveryResult {
  const QuikotDeliveryResult({
    required this.accepted,
    required this.wasStub,
    this.message,
    this.ackId,
  });

  final bool accepted;
  final bool wasStub;
  final String? message;
  final String? ackId;
}
