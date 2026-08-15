import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/printing/print_document.dart';
import 'package:restaurant_pos/models/printing/printer_types.dart';
import 'package:restaurant_pos/services/printing/adapters/bluetooth/bluetooth_printer_adapter.dart';
import 'package:restaurant_pos/services/printing/adapters/bluetooth/bluetooth_printer_port.dart';
import 'package:restaurant_pos/services/printing/adapters/bluetooth/platform_bluetooth_printer_port.dart';
import 'package:restaurant_pos/services/printing/adapters/printer_adapter.dart';
import 'package:restaurant_pos/services/printing/esc_pos_encoder.dart';

void main() {
  group('BluetoothPrinterAdapter', () {
    const address = 'AA:BB:CC:DD:EE:FF';
    late FakeBluetoothPrinterPort port;
    late BluetoothPrinterAdapter adapter;

    setUp(() {
      port = FakeBluetoothPrinterPort(
        devices: const [
          BluetoothPrinterDeviceInfo(
            address: address,
            displayName: 'Kitchen BT',
            bonded: false,
          ),
        ],
      );
      adapter = BluetoothPrinterAdapter(
        id: 'bt-$address',
        displayName: 'Kitchen BT',
        address: address,
        port: port,
        connectTimeout: const Duration(milliseconds: 200),
        writeTimeout: const Duration(milliseconds: 200),
      );
    });

    test('is non-stub Bluetooth transport', () {
      expect(adapter.transport, PrinterTransportKind.bluetooth);
      expect(adapter.capabilities.isStub, isFalse);
      expect(adapter.address, address);
      expect(BluetoothPrinterAdapter.addressFromDeviceId('bt-$address'), address);
    });

    test('pair then connect / write ESC/POS / disconnect', () async {
      final bytes = EscPosEncoder().encode(
        PrintDocument.fromPlainText(
          'BT OK\n',
          jobKind: PrintJobKind.kot,
        ),
      );

      expect(await adapter.pair(), isTrue);
      expect(adapter.isPaired, isTrue);
      expect(port.pairCount, 1);

      await adapter.connect();
      expect(adapter.connectionState, PrinterConnectionState.connected);
      expect(port.openAddresses, contains(address));

      final result = await adapter.write(bytes);
      expect(result.accepted, isTrue);
      expect(result.wasStub, isFalse);
      expect(result.byteCount, bytes.length);
      expect(result.message, contains(address));
      expect(port.writeCount, 1);
      expect(port.writtenByAddress[address]!.take(2), [0x1B, 0x40]);

      await adapter.disconnect();
      expect(adapter.connectionState, PrinterConnectionState.disconnected);
      expect(port.openAddresses, isEmpty);
    });

    test('connect auto-pairs when needed', () async {
      await adapter.connect();
      expect(adapter.isPaired, isTrue);
      expect(port.bondedAddresses, contains(address));
      expect(port.openCount, 1);
    });

    test('write without connect is rejected', () async {
      final result = await adapter.write(Uint8List.fromList([0x1B, 0x40]));
      expect(result.accepted, isFalse);
      expect(result.message, contains('Not connected'));
    });

    test('permission denial leaves adapter in error', () async {
      port.grantPermissions = false;
      await expectLater(adapter.connect(), throwsStateError);
      expect(adapter.connectionState, PrinterConnectionState.error);
      expect(adapter.lastError, contains('permission'));
    });

    test('reconnects after dropped socket then writes', () async {
      await adapter.connect();
      port.drop(address);
      expect(port.openAddresses, isEmpty);

      final result = await adapter.write([0x1B, 0x40, 0x0A]);
      expect(result.accepted, isTrue);
      expect(adapter.reconnectCount, 1);
      expect(port.openCount, greaterThanOrEqualTo(2));
      expect(port.writeCount, 1);
    });

    test('exhausted reconnect leaves error status', () async {
      final strict = BluetoothPrinterAdapter(
        id: 'bt-strict',
        displayName: 'Strict',
        address: address,
        port: port,
        maxReconnectAttempts: 0,
      );
      await strict.connect();
      port.drop(address);
      port.failNextWrite = true;
      final result = await strict.write([1, 2, 3]);
      expect(result.accepted, isFalse);
      expect(strict.connectionState, PrinterConnectionState.error);
    });

    test('configureAddress updates MAC and disconnects', () async {
      await adapter.connect();
      const next = '11:22:33:44:55:66';
      port.devices.add(
        const BluetoothPrinterDeviceInfo(
          address: next,
          displayName: 'Other',
          bonded: true,
        ),
      );
      await adapter.configureAddress(next);
      expect(adapter.connectionState, PrinterConnectionState.disconnected);
      expect(adapter.address, next);
      await adapter.connect();
      expect(port.openAddresses, contains(next));
    });

    test('probeStatus reports bonded ready / unknown', () async {
      expect(await adapter.probeStatus(), PrinterStatus.unknown);
      await adapter.pair();
      expect(await adapter.probeStatus(), PrinterStatus.ready);
      await adapter.connect();
      expect(await adapter.probeStatus(), PrinterStatus.ready);
    });

    test('listDevices returns bonded and optional scan', () async {
      final bonded = await port.listDevices();
      expect(bonded, isEmpty);
      await port.pair(address);
      expect(await port.listDevices(), hasLength(1));
      final scanned = await port.listDevices(includeUnbondedScan: true);
      expect(scanned, hasLength(1));
    });
  });
}
