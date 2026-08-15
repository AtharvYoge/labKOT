import 'dart:typed_data';

/// Platform-discovered Bluetooth classic device (session-only).
class BluetoothPrinterDeviceInfo {
  const BluetoothPrinterDeviceInfo({
    required this.address,
    required this.displayName,
    this.bonded = false,
  });

  /// MAC address (`AA:BB:CC:DD:EE:FF`).
  final String address;
  final String displayName;
  final bool bonded;

  /// Stable adapter / prefs id.
  String get deviceId => 'bt-${address.toUpperCase()}';

  factory BluetoothPrinterDeviceInfo.fromMap(Map<Object?, Object?> map) {
    return BluetoothPrinterDeviceInfo(
      address: map['address']?.toString() ?? '',
      displayName: map['displayName']?.toString() ?? 'Bluetooth Printer',
      bonded: map['bonded'] as bool? ?? false,
    );
  }

  Map<String, Object?> toMap() => {
        'address': address,
        'displayName': displayName,
        'bonded': bonded,
        'deviceId': deviceId,
      };
}

/// Low-level Classic Bluetooth (SPP) transport for ESC/POS bytes.
abstract class BluetoothPrinterPort {
  Future<bool> isSupported();

  /// Bonded devices plus optional scan results.
  Future<List<BluetoothPrinterDeviceInfo>> listDevices({
    bool includeUnbondedScan = false,
    Duration scanDuration = const Duration(seconds: 4),
  });

  /// Requests OS Bluetooth permissions when required.
  Future<bool> ensurePermissions();

  /// Starts / completes pairing (createBond). Returns true when bonded.
  Future<bool> pair(String address);

  Future<bool> isBonded(String address);

  Future<void> open(
    String address, {
    Duration timeout = const Duration(seconds: 8),
  });

  Future<int> write(
    String address,
    Uint8List bytes, {
    Duration timeout = const Duration(seconds: 5),
  });

  Future<void> close(String address);
}
