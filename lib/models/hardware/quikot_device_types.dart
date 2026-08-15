/// QuiKOT device roles — map physical buttons / station lights to LabKOT flows.
enum QuikotDeviceRole {
  /// Table-side call button (waiter notify).
  waiterCall,

  /// Kitchen bump / acknowledge station.
  kitchenBump,

  /// Manager / panic alert channel.
  managerAlert,

  /// Generic / unassigned simulated device.
  general,
}

extension QuikotDeviceRoleX on QuikotDeviceRole {
  String get label => switch (this) {
        QuikotDeviceRole.waiterCall => 'Waiter Call',
        QuikotDeviceRole.kitchenBump => 'Kitchen Bump',
        QuikotDeviceRole.managerAlert => 'Manager Alert',
        QuikotDeviceRole.general => 'General',
      };

  String get storageValue => name;

  static QuikotDeviceRole parse(String? raw) {
    for (final value in QuikotDeviceRole.values) {
      if (value.name == raw) return value;
    }
    return QuikotDeviceRole.general;
  }
}

/// Live / last-known device status (session cache — not persisted).
enum QuikotDeviceStatus { unknown, online, offline, busy, error }

extension QuikotDeviceStatusX on QuikotDeviceStatus {
  String get label => switch (this) {
        QuikotDeviceStatus.unknown => 'Unknown',
        QuikotDeviceStatus.online => 'Online',
        QuikotDeviceStatus.offline => 'Offline',
        QuikotDeviceStatus.busy => 'Busy',
        QuikotDeviceStatus.error => 'Error',
      };
}

/// Transport label — adapters specialize by kind; Step 7.6 stubs do no I/O.
enum QuikotTransportKind { simulated, lan, ble, mqtt }

extension QuikotTransportKindX on QuikotTransportKind {
  String get label => switch (this) {
        QuikotTransportKind.simulated => 'Simulated',
        QuikotTransportKind.lan => 'LAN',
        QuikotTransportKind.ble => 'BLE',
        QuikotTransportKind.mqtt => 'MQTT',
      };

  String get storageValue => name;

  static QuikotTransportKind parse(String? raw) {
    for (final value in QuikotTransportKind.values) {
      if (value.name == raw) return value;
    }
    return QuikotTransportKind.simulated;
  }
}

/// Pairing lifecycle for a QuiKOT device (session + optional persist of token).
enum QuikotPairingState {
  unpaired,
  pairing,
  paired,
  revoked,
}

extension QuikotPairingStateX on QuikotPairingState {
  String get label => switch (this) {
        QuikotPairingState.unpaired => 'Unpaired',
        QuikotPairingState.pairing => 'Pairing',
        QuikotPairingState.paired => 'Paired',
        QuikotPairingState.revoked => 'Revoked',
      };

  bool get isPaired => this == QuikotPairingState.paired;

  String get storageValue => name;

  static QuikotPairingState parse(String? raw) {
    for (final value in QuikotPairingState.values) {
      if (value.name == raw) return value;
    }
    return QuikotPairingState.unpaired;
  }
}

/// Declared QuiKOT features — simulated ESP32 reports conservative defaults.
class QuikotDeviceCapabilities {
  const QuikotDeviceCapabilities({
    this.supportsButtons = true,
    this.supportsLeds = true,
    this.supportsBuzzer = false,
    this.supportsHeartbeat = true,
    this.supportsDisplay = false,
    this.buttonCount = 1,
    this.isStub = true,
    this.firmwareLabel = 'sim-esp32',
  });

  final bool supportsButtons;
  final bool supportsLeds;
  final bool supportsBuzzer;
  final bool supportsHeartbeat;
  final bool supportsDisplay;
  final int buttonCount;

  /// True for Step 7.6 stub / simulated adapters (no real hardware I/O).
  final bool isStub;
  final String firmwareLabel;

  Map<String, dynamic> toJson() => {
        'supportsButtons': supportsButtons,
        'supportsLeds': supportsLeds,
        'supportsBuzzer': supportsBuzzer,
        'supportsHeartbeat': supportsHeartbeat,
        'supportsDisplay': supportsDisplay,
        'buttonCount': buttonCount,
        'isStub': isStub,
        'firmwareLabel': firmwareLabel,
      };
}

/// Persisted QuiKOT device entry under [QuikotDevicePreferences].
class SavedQuikotDevice {
  const SavedQuikotDevice({
    required this.id,
    required this.displayName,
    required this.role,
    this.transport = QuikotTransportKind.simulated,
    this.pairingToken,
    this.tableNumber,
    this.stationId,
  });

  final String id;
  final String displayName;
  final QuikotDeviceRole role;
  final QuikotTransportKind transport;

  /// Opaque pairing token issued by the management service (stub).
  final String? pairingToken;

  /// Optional table binding for waiter-call devices.
  final int? tableNumber;

  /// Optional kitchen station binding for bump devices.
  final String? stationId;

  SavedQuikotDevice copyWith({
    String? id,
    String? displayName,
    QuikotDeviceRole? role,
    QuikotTransportKind? transport,
    String? pairingToken,
    int? tableNumber,
    String? stationId,
    bool clearPairingToken = false,
    bool clearTableNumber = false,
    bool clearStationId = false,
  }) {
    return SavedQuikotDevice(
      id: id ?? this.id,
      displayName: displayName ?? this.displayName,
      role: role ?? this.role,
      transport: transport ?? this.transport,
      pairingToken:
          clearPairingToken ? null : (pairingToken ?? this.pairingToken),
      tableNumber:
          clearTableNumber ? null : (tableNumber ?? this.tableNumber),
      stationId: clearStationId ? null : (stationId ?? this.stationId),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'displayName': displayName,
        'role': role.storageValue,
        'transport': transport.storageValue,
        'pairingToken': pairingToken,
        'tableNumber': tableNumber,
        'stationId': stationId,
      };

  factory SavedQuikotDevice.fromJson(Map<String, dynamic> json) {
    return SavedQuikotDevice(
      id: json['id']?.toString() ?? '',
      displayName: json['displayName']?.toString() ?? 'QuiKOT Device',
      role: QuikotDeviceRoleX.parse(json['role']?.toString()),
      transport: QuikotTransportKindX.parse(json['transport']?.toString()),
      pairingToken: json['pairingToken']?.toString(),
      tableNumber: json['tableNumber'] as int?,
      stationId: json['stationId']?.toString(),
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! SavedQuikotDevice) return false;
    return other.id == id &&
        other.displayName == displayName &&
        other.role == role &&
        other.transport == transport &&
        other.pairingToken == pairingToken &&
        other.tableNumber == tableNumber &&
        other.stationId == stationId;
  }

  @override
  int get hashCode => Object.hash(
        id,
        displayName,
        role,
        transport,
        pairingToken,
        tableNumber,
        stationId,
      );
}

/// Session discovery result — not written to ConfigurationSnapshot.
class DiscoveredQuikotDevice {
  const DiscoveredQuikotDevice({
    required this.id,
    required this.displayName,
    required this.transport,
    required this.status,
    this.suggestedRole,
    this.firmwareLabel = 'sim-esp32',
    this.discoveredAt,
  });

  final String id;
  final String displayName;
  final QuikotTransportKind transport;
  final QuikotDeviceStatus status;
  final QuikotDeviceRole? suggestedRole;
  final String firmwareLabel;
  final DateTime? discoveredAt;

  SavedQuikotDevice toSaved({QuikotDeviceRole? role}) {
    return SavedQuikotDevice(
      id: id,
      displayName: displayName,
      role: role ?? suggestedRole ?? QuikotDeviceRole.general,
      transport: transport,
    );
  }
}

/// Last heartbeat sample observed from a device (session-only).
class QuikotHeartbeat {
  const QuikotHeartbeat({
    required this.deviceId,
    required this.receivedAt,
    this.uptimeMs,
    this.rssi,
    this.firmwareLabel,
  });

  final String deviceId;
  final DateTime receivedAt;
  final int? uptimeMs;
  final int? rssi;
  final String? firmwareLabel;

  Duration age([DateTime? now]) =>
      (now ?? DateTime.now()).difference(receivedAt);

  bool isStale({
    Duration threshold = const Duration(seconds: 30),
    DateTime? now,
  }) =>
      age(now) > threshold;
}
