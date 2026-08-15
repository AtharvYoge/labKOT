import '../../../models/printing/printer_types.dart';
import 'bluetooth/bluetooth_printer_adapter.dart';
import 'bluetooth/bluetooth_printer_port.dart';
import 'bluetooth/platform_bluetooth_printer_port.dart';
import 'lan/lan_printer_adapter.dart';
import 'lan/lan_printer_port.dart';
import 'printer_adapter.dart';
import 'stub_printer_adapters.dart';
import 'usb/platform_usb_printer_port.dart';
import 'usb/usb_printer_adapter.dart';
import 'usb/usb_printer_port.dart';

/// Creates pluggable [PrinterAdapter]s by [PrinterTransportKind].
///
/// USB, LAN, and Bluetooth use production adapters. Simulated remains a stub.
abstract final class PrinterAdapterFactory {
  /// Production adapter for [transport] (USB + LAN + BT real; sim stub).
  static PrinterAdapter create({
    required String id,
    required String displayName,
    required PrinterTransportKind transport,
    bool online = true,
    int charactersPerLine = 32,
    UsbPrinterPort? usbPort,
    String? platformDeviceId,
    LanPrinterPort? lanPort,
    String? host,
    int? port,
    BluetoothPrinterPort? bluetoothPort,
    String? bluetoothAddress,
    Duration? connectTimeout,
    Duration? writeTimeout,
    int? maxReconnectAttempts,
  }) {
    return switch (transport) {
      PrinterTransportKind.usb => UsbPrinterAdapter(
          id: id,
          displayName: displayName,
          charactersPerLine: charactersPerLine,
          port: usbPort,
          platformDeviceId: platformDeviceId,
        ),
      PrinterTransportKind.lan => LanPrinterAdapter(
          id: id,
          displayName: displayName,
          host: host ?? '',
          port: port ?? LanPrinterEndpoint.defaultPort,
          portTransport: lanPort,
          charactersPerLine: charactersPerLine,
          connectTimeout: connectTimeout ?? const Duration(seconds: 5),
          writeTimeout: writeTimeout ?? const Duration(seconds: 5),
          maxReconnectAttempts: maxReconnectAttempts ?? 1,
        ),
      PrinterTransportKind.bluetooth => BluetoothPrinterAdapter(
          id: id,
          displayName: displayName,
          address: bluetoothAddress ??
              BluetoothPrinterAdapter.addressFromDeviceId(id) ??
              '',
          port: bluetoothPort,
          charactersPerLine: charactersPerLine,
          connectTimeout: connectTimeout ?? const Duration(seconds: 8),
          writeTimeout: writeTimeout ?? const Duration(seconds: 5),
          maxReconnectAttempts: maxReconnectAttempts ?? 1,
        ),
      PrinterTransportKind.simulated => StubSimulatedPrinterAdapter(
          id: id,
          displayName: displayName,
          online: online,
          charactersPerLine: charactersPerLine,
        ),
    };
  }

  /// Explicit stubs for unit tests / Studio simulation.
  static PrinterAdapter stubFor({
    required String id,
    required String displayName,
    required PrinterTransportKind transport,
    bool online = true,
    int charactersPerLine = 32,
  }) {
    return switch (transport) {
      PrinterTransportKind.usb => StubUsbPrinterAdapter(
          id: id,
          displayName: displayName,
          online: online,
          charactersPerLine: charactersPerLine,
        ),
      PrinterTransportKind.lan => StubLanPrinterAdapter(
          id: id,
          displayName: displayName,
          online: online,
          charactersPerLine: charactersPerLine,
        ),
      PrinterTransportKind.bluetooth => StubBluetoothPrinterAdapter(
          id: id,
          displayName: displayName,
          online: online,
          charactersPerLine: charactersPerLine,
        ),
      PrinterTransportKind.simulated => StubSimulatedPrinterAdapter(
          id: id,
          displayName: displayName,
          online: online,
          charactersPerLine: charactersPerLine,
        ),
    };
  }

  /// Lists USB printers from the platform host controller (empty if unsupported).
  static Future<List<UsbPrinterDeviceInfo>> listUsbDevices({
    UsbPrinterPort? port,
  }) {
    return (port ?? PlatformUsbPrinterPort.instance).listDevices();
  }

  /// Lists Classic Bluetooth printers (bonded by default).
  static Future<List<BluetoothPrinterDeviceInfo>> listBluetoothDevices({
    BluetoothPrinterPort? port,
    bool includeUnbondedScan = false,
    Duration scanDuration = const Duration(seconds: 4),
  }) {
    return (port ?? PlatformBluetoothPrinterPort.instance).listDevices(
      includeUnbondedScan: includeUnbondedScan,
      scanDuration: scanDuration,
    );
  }
}
