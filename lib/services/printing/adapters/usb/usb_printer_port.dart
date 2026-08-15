import 'dart:typed_data';

/// Platform-discovered USB device descriptor (session-only).
class UsbPrinterDeviceInfo {
  const UsbPrinterDeviceInfo({
    required this.deviceId,
    required this.displayName,
    required this.vendorId,
    required this.productId,
    this.hasPermission = false,
  });

  /// Stable id used as [PrinterAdapter.id] / [SavedPrinter.id].
  final String deviceId;
  final String displayName;
  final int vendorId;
  final int productId;
  final bool hasPermission;

  factory UsbPrinterDeviceInfo.fromMap(Map<Object?, Object?> map) {
    return UsbPrinterDeviceInfo(
      deviceId: map['deviceId']?.toString() ?? '',
      displayName: map['displayName']?.toString() ?? 'USB Printer',
      vendorId: (map['vendorId'] as num?)?.toInt() ?? 0,
      productId: (map['productId'] as num?)?.toInt() ?? 0,
      hasPermission: map['hasPermission'] as bool? ?? false,
    );
  }

  Map<String, Object?> toMap() => {
        'deviceId': deviceId,
        'displayName': displayName,
        'vendorId': vendorId,
        'productId': productId,
        'hasPermission': hasPermission,
      };
}

/// Low-level USB transport for already-encoded ESC/POS bytes.
///
/// Adapters never talk to USB APIs directly — they go through this port so
/// unit tests can inject a fake and platforms can swap implementations.
abstract class UsbPrinterPort {
  /// Whether this runtime can open real USB host devices.
  Future<bool> isSupported();

  Future<List<UsbPrinterDeviceInfo>> listDevices();

  /// Requests OS USB permission when required (Android). No-op when granted.
  Future<bool> requestPermission(String deviceId);

  Future<void> open(String deviceId);

  /// Writes raw ESC/POS [bytes]. Returns the number of bytes accepted.
  Future<int> write(String deviceId, Uint8List bytes);

  Future<void> close(String deviceId);
}
