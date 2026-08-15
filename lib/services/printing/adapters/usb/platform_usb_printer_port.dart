import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'usb_printer_port.dart';

/// Method-channel USB host transport (`labkot/usb_printer`).
///
/// Android: UsbManager + bulk OUT (USB Printer Class 0x07 preferred).
/// Other platforms: [isSupported] is false; list/open/write fail clearly.
class PlatformUsbPrinterPort implements UsbPrinterPort {
  PlatformUsbPrinterPort({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(_channelName);

  static const _channelName = 'labkot/usb_printer';

  static final PlatformUsbPrinterPort instance = PlatformUsbPrinterPort();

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
  Future<List<UsbPrinterDeviceInfo>> listDevices() async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('listDevices');
      if (raw == null) return const [];
      return [
        for (final entry in raw)
          if (entry is Map)
            UsbPrinterDeviceInfo.fromMap(Map<Object?, Object?>.from(entry)),
      ];
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  @override
  Future<bool> requestPermission(String deviceId) async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'requestPermission',
        {'deviceId': deviceId},
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<void> open(String deviceId) async {
    await _channel.invokeMethod<void>('open', {'deviceId': deviceId});
  }

  @override
  Future<int> write(String deviceId, Uint8List bytes) async {
    final result = await _channel.invokeMethod<int>(
      'write',
      {
        'deviceId': deviceId,
        'bytes': bytes,
      },
    );
    return result ?? 0;
  }

  @override
  Future<void> close(String deviceId) async {
    try {
      await _channel.invokeMethod<void>('close', {'deviceId': deviceId});
    } on MissingPluginException {
      // Already closed / unsupported.
    } on PlatformException {
      // Best-effort close.
    }
  }
}

/// In-memory USB port for unit tests — no platform channel.
class FakeUsbPrinterPort implements UsbPrinterPort {
  FakeUsbPrinterPort({
    List<UsbPrinterDeviceInfo>? devices,
    this.supported = true,
    this.grantPermission = true,
  }) : devices = List.of(devices ?? const []);

  final List<UsbPrinterDeviceInfo> devices;
  bool supported;
  bool grantPermission;
  bool failNextWrite = false;
  bool failOpen = false;

  final Set<String> openDevices = {};
  final Map<String, List<int>> writtenByDevice = {};
  int writeCount = 0;

  @override
  Future<bool> isSupported() async => supported;

  @override
  Future<List<UsbPrinterDeviceInfo>> listDevices() async =>
      List.unmodifiable(devices);

  @override
  Future<bool> requestPermission(String deviceId) async => grantPermission;

  @override
  Future<void> open(String deviceId) async {
    if (!supported) {
      throw StateError('USB printing is not supported on this platform');
    }
    if (failOpen) {
      throw StateError('Fake USB open failed for $deviceId');
    }
    if (!devices.any((d) => d.deviceId == deviceId)) {
      throw StateError('USB device not found: $deviceId');
    }
    openDevices.add(deviceId);
  }

  @override
  Future<int> write(String deviceId, Uint8List bytes) async {
    if (!openDevices.contains(deviceId)) {
      throw StateError('USB device not open: $deviceId');
    }
    if (failNextWrite) {
      failNextWrite = false;
      throw StateError('Fake USB write rejected');
    }
    writtenByDevice.putIfAbsent(deviceId, () => []).addAll(bytes);
    writeCount++;
    return bytes.length;
  }

  @override
  Future<void> close(String deviceId) async {
    openDevices.remove(deviceId);
  }
}
