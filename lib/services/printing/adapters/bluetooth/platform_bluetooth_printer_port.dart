import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'bluetooth_printer_port.dart';

/// Method-channel Classic Bluetooth SPP transport (`labkot/bt_printer`).
///
/// Android: BluetoothAdapter + RFCOMM SPP UUID. Other platforms: unsupported.
class PlatformBluetoothPrinterPort implements BluetoothPrinterPort {
  PlatformBluetoothPrinterPort({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(_channelName);

  static const _channelName = 'labkot/bt_printer';

  static final PlatformBluetoothPrinterPort instance =
      PlatformBluetoothPrinterPort();

  final MethodChannel _channel;

  @override
  Future<bool> isSupported() async {
    if (kIsWeb) return false;
    try {
      final result = await _channel.invokeMethod<bool>('isSupported');
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<List<BluetoothPrinterDeviceInfo>> listDevices({
    bool includeUnbondedScan = false,
    Duration scanDuration = const Duration(seconds: 4),
  }) async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>(
        'listDevices',
        {
          'includeUnbondedScan': includeUnbondedScan,
          'scanMs': scanDuration.inMilliseconds,
        },
      );
      if (raw == null) return const [];
      return [
        for (final entry in raw)
          if (entry is Map)
            BluetoothPrinterDeviceInfo.fromMap(
              Map<Object?, Object?>.from(entry),
            ),
      ];
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  @override
  Future<bool> ensurePermissions() async {
    try {
      final result = await _channel.invokeMethod<bool>('ensurePermissions');
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> pair(String address) async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'pair',
        {'address': address},
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> isBonded(String address) async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'isBonded',
        {'address': address},
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<void> open(
    String address, {
    Duration timeout = const Duration(seconds: 8),
  }) async {
    await _channel.invokeMethod<void>(
      'open',
      {
        'address': address,
        'timeoutMs': timeout.inMilliseconds,
      },
    );
  }

  @override
  Future<int> write(
    String address,
    Uint8List bytes, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final result = await _channel.invokeMethod<int>(
      'write',
      {
        'address': address,
        'bytes': bytes,
        'timeoutMs': timeout.inMilliseconds,
      },
    );
    return result ?? 0;
  }

  @override
  Future<void> close(String address) async {
    try {
      await _channel.invokeMethod<void>('close', {'address': address});
    } on MissingPluginException {
      // Already closed / unsupported.
    } on PlatformException {
      // Best-effort close.
    }
  }
}

/// In-memory Bluetooth port for unit tests — no RFCOMM I/O.
class FakeBluetoothPrinterPort implements BluetoothPrinterPort {
  FakeBluetoothPrinterPort({
    List<BluetoothPrinterDeviceInfo>? devices,
    this.supported = true,
    this.grantPermissions = true,
  }) : devices = List.of(devices ?? const []);

  final List<BluetoothPrinterDeviceInfo> devices;
  bool supported;
  bool grantPermissions;
  bool failNextWrite = false;
  bool failOpen = false;
  bool autoPair = true;

  final Set<String> openAddresses = {};
  final Set<String> bondedAddresses = {};
  final Map<String, List<int>> writtenByAddress = {};
  int writeCount = 0;
  int openCount = 0;
  int pairCount = 0;

  @override
  Future<bool> isSupported() async => supported;

  @override
  Future<List<BluetoothPrinterDeviceInfo>> listDevices({
    bool includeUnbondedScan = false,
    Duration scanDuration = const Duration(seconds: 4),
  }) async {
    if (!includeUnbondedScan) {
      return [
        for (final d in devices)
          if (d.bonded || bondedAddresses.contains(d.address.toUpperCase()))
            d,
      ];
    }
    return List.unmodifiable(devices);
  }

  @override
  Future<bool> ensurePermissions() async => grantPermissions;

  @override
  Future<bool> pair(String address) async {
    pairCount++;
    if (!supported || !grantPermissions) return false;
    if (!autoPair) return false;
    final normalized = address.toUpperCase();
    bondedAddresses.add(normalized);
    final index = devices.indexWhere(
      (d) => d.address.toUpperCase() == normalized,
    );
    if (index >= 0) {
      final existing = devices[index];
      devices[index] = BluetoothPrinterDeviceInfo(
        address: existing.address,
        displayName: existing.displayName,
        bonded: true,
      );
    }
    return true;
  }

  @override
  Future<bool> isBonded(String address) async {
    final normalized = address.toUpperCase();
    if (bondedAddresses.contains(normalized)) return true;
    return devices.any(
      (d) => d.address.toUpperCase() == normalized && d.bonded,
    );
  }

  @override
  Future<void> open(
    String address, {
    Duration timeout = const Duration(seconds: 8),
  }) async {
    if (!supported) {
      throw StateError('Bluetooth printing is not supported on this platform');
    }
    if (!grantPermissions) {
      throw StateError('Bluetooth permission denied');
    }
    if (failOpen) {
      throw StateError('Fake Bluetooth open failed for $address');
    }
    final normalized = address.toUpperCase();
    if (normalized.isEmpty) {
      throw StateError('Bluetooth address is not configured');
    }
    final known = devices.any((d) => d.address.toUpperCase() == normalized);
    if (!known && !bondedAddresses.contains(normalized)) {
      throw StateError('Bluetooth device not found: $address');
    }
    if (!await isBonded(normalized)) {
      final paired = await pair(normalized);
      if (!paired) {
        throw StateError('Bluetooth pairing failed for $address');
      }
    }
    openCount++;
    openAddresses.add(normalized);
  }

  @override
  Future<int> write(
    String address,
    Uint8List bytes, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final normalized = address.toUpperCase();
    if (!openAddresses.contains(normalized)) {
      throw StateError('Bluetooth socket not open for $address');
    }
    if (failNextWrite) {
      failNextWrite = false;
      openAddresses.remove(normalized);
      throw StateError('Fake Bluetooth write rejected');
    }
    writtenByAddress.putIfAbsent(normalized, () => []).addAll(bytes);
    writeCount++;
    return bytes.length;
  }

  @override
  Future<void> close(String address) async {
    openAddresses.remove(address.toUpperCase());
  }

  void drop(String address) {
    openAddresses.remove(address.toUpperCase());
  }
}
