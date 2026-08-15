import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/printing/printer_types.dart';
import 'package:restaurant_pos/services/printing/adapters/printer_adapter.dart';
import 'package:restaurant_pos/services/printing/adapters/usb/platform_usb_printer_port.dart';
import 'package:restaurant_pos/services/printing/adapters/usb/usb_printer_adapter.dart';
import 'package:restaurant_pos/services/printing/adapters/usb/usb_printer_port.dart';
import 'package:restaurant_pos/services/printing/esc_pos_encoder.dart';
import 'package:restaurant_pos/models/printing/print_document.dart';

void main() {
  group('UsbPrinterAdapter', () {
    late FakeUsbPrinterPort port;
    late UsbPrinterAdapter adapter;

    setUp(() {
      port = FakeUsbPrinterPort(
        devices: const [
          UsbPrinterDeviceInfo(
            deviceId: 'usb-test-1',
            displayName: 'Test Thermal',
            vendorId: 0x0483,
            productId: 0x5740,
            hasPermission: true,
          ),
        ],
      );
      adapter = UsbPrinterAdapter(
        id: 'usb-test-1',
        displayName: 'Test Thermal',
        port: port,
      );
    });

    test('is non-stub USB transport', () {
      expect(adapter.transport, PrinterTransportKind.usb);
      expect(adapter.capabilities.isStub, isFalse);
      expect(adapter.connectionState, PrinterConnectionState.disconnected);
    });

    test('connect / write ESC/POS / disconnect over port', () async {
      final bytes = EscPosEncoder().encode(
        PrintDocument.fromPlainText(
          'USB OK\n',
          jobKind: PrintJobKind.receipt,
        ),
      );

      await adapter.connect();
      expect(adapter.connectionState, PrinterConnectionState.connected);
      expect(port.openDevices, contains('usb-test-1'));

      final result = await adapter.write(bytes);
      expect(result.accepted, isTrue);
      expect(result.wasStub, isFalse);
      expect(result.byteCount, bytes.length);
      expect(adapter.writeCount, 1);
      expect(adapter.lastWrittenBytes.take(2), [0x1B, 0x40]);
      expect(port.writtenByDevice['usb-test-1']!.take(2), [0x1B, 0x40]);

      await adapter.disconnect();
      expect(adapter.connectionState, PrinterConnectionState.disconnected);
      expect(port.openDevices, isEmpty);
    });

    test('write without connect is rejected', () async {
      final result = await adapter.write(Uint8List.fromList([0x1B, 0x40]));
      expect(result.accepted, isFalse);
      expect(result.wasStub, isFalse);
      expect(result.message, contains('Not connected'));
    });

    test('permission denial leaves adapter in error', () async {
      port.grantPermission = false;
      await expectLater(adapter.connect(), throwsStateError);
      expect(adapter.connectionState, PrinterConnectionState.error);
      expect(adapter.lastError, contains('permission'));
    });

    test('write failure returns rejected result without throwing', () async {
      await adapter.connect();
      port.failNextWrite = true;
      final result = await adapter.write([1, 2, 3]);
      expect(result.accepted, isFalse);
      expect(result.message, contains('rejected'));
    });

    test('probeStatus reflects presence and connection', () async {
      expect(await adapter.probeStatus(), PrinterStatus.unknown);
      await adapter.connect();
      expect(await adapter.probeStatus(), PrinterStatus.ready);
      port.devices.clear();
      expect(await adapter.probeStatus(), PrinterStatus.offline);
    });

    test('unsupported platform fails connect', () async {
      port.supported = false;
      await expectLater(adapter.connect(), throwsStateError);
      expect(adapter.connectionState, PrinterConnectionState.error);
    });
  });
}
