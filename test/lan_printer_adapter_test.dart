import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/printing/print_document.dart';
import 'package:restaurant_pos/models/printing/printer_types.dart';
import 'package:restaurant_pos/services/printing/adapters/lan/fake_lan_printer_port.dart';
import 'package:restaurant_pos/services/printing/adapters/lan/lan_printer_adapter.dart';
import 'package:restaurant_pos/services/printing/adapters/printer_adapter.dart';
import 'package:restaurant_pos/services/printing/esc_pos_encoder.dart';

void main() {
  group('LanPrinterAdapter', () {
    late FakeLanPrinterPort port;
    late LanPrinterAdapter adapter;

    setUp(() {
      port = FakeLanPrinterPort();
      adapter = LanPrinterAdapter(
        id: 'lan-kitchen',
        displayName: 'Kitchen LAN',
        host: '10.0.0.50',
        port: 9100,
        portTransport: port,
        connectTimeout: const Duration(milliseconds: 200),
        writeTimeout: const Duration(milliseconds: 200),
      );
    });

    test('is non-stub LAN transport with host/port', () {
      expect(adapter.transport, PrinterTransportKind.lan);
      expect(adapter.capabilities.isStub, isFalse);
      expect(adapter.host, '10.0.0.50');
      expect(adapter.port, 9100);
      expect(adapter.endpoint.label, '10.0.0.50:9100');
    });

    test('connect / write ESC/POS / disconnect', () async {
      final bytes = EscPosEncoder().encode(
        PrintDocument.fromPlainText(
          'LAN OK\n',
          jobKind: PrintJobKind.receipt,
          charactersPerLine: 42,
        ),
      );

      await adapter.connect();
      expect(adapter.connectionState, PrinterConnectionState.connected);
      expect(port.openEndpoints, contains('10.0.0.50:9100'));

      final result = await adapter.write(bytes);
      expect(result.accepted, isTrue);
      expect(result.wasStub, isFalse);
      expect(result.byteCount, bytes.length);
      expect(result.message, contains('10.0.0.50:9100'));
      expect(port.writeCount, 1);
      expect(
        port.writtenByEndpoint['10.0.0.50:9100']!.take(2),
        [0x1B, 0x40],
      );

      await adapter.disconnect();
      expect(adapter.connectionState, PrinterConnectionState.disconnected);
      expect(port.openEndpoints, isEmpty);
    });

    test('write without connect is rejected', () async {
      final result = await adapter.write(Uint8List.fromList([0x1B, 0x40]));
      expect(result.accepted, isFalse);
      expect(result.message, contains('Not connected'));
    });

    test('unreachable host fails connect with timeout path', () async {
      port.reachable = false;
      port.failOpen = true;
      await expectLater(adapter.connect(), throwsStateError);
      expect(adapter.connectionState, PrinterConnectionState.error);
      expect(adapter.lastError, contains('failed'));
    });

    test('disconnect during reconnect cancels the write', () async {
      port.openDelay = const Duration(milliseconds: 40);
      await adapter.connect();
      port.drop(adapter.endpoint);
      final writeFuture = adapter.write([0x1B, 0x40, 0x0A]);
      await adapter.disconnect();
      final result = await writeFuture;
      expect(result.accepted, isFalse);
      expect(result.message, contains('cancelled'));
    });

    test('reconnects after dropped socket then writes', () async {
      await adapter.connect();
      port.drop(adapter.endpoint);
      expect(port.openEndpoints, isEmpty);

      final result = await adapter.write([0x1B, 0x40, 0x0A]);
      expect(result.accepted, isTrue);
      expect(adapter.reconnectCount, 1);
      expect(port.openCount, greaterThanOrEqualTo(2));
      expect(port.writeCount, 1);
    });

    test('exhausted reconnect leaves error status', () async {
      final strict = LanPrinterAdapter(
        id: 'lan-strict',
        displayName: 'Strict',
        host: '10.0.0.9',
        portTransport: port,
        maxReconnectAttempts: 0,
      );
      await strict.connect();
      port.drop(strict.endpoint);
      port.failNextWrite = true;
      final result = await strict.write([1, 2, 3]);
      expect(result.accepted, isFalse);
      expect(strict.connectionState, PrinterConnectionState.error);
    });

    test('configureEndpoint updates host/port and disconnects', () async {
      await adapter.connect();
      await adapter.configureEndpoint(host: '10.0.0.51', port: 9101);
      expect(adapter.connectionState, PrinterConnectionState.disconnected);
      expect(adapter.host, '10.0.0.51');
      expect(adapter.port, 9101);
      await adapter.connect();
      expect(port.openEndpoints, contains('10.0.0.51:9101'));
    });

    test('probeStatus reports ready / offline', () async {
      expect(await adapter.probeStatus(), PrinterStatus.ready);
      await adapter.connect();
      expect(await adapter.probeStatus(), PrinterStatus.ready);
      await adapter.disconnect();
      port.reachable = false;
      expect(await adapter.probeStatus(), PrinterStatus.offline);
    });

    test('missing host is not configured', () {
      final empty = LanPrinterAdapter(
        id: 'lan-empty',
        displayName: 'Empty',
        host: '',
        portTransport: port,
      );
      expect(empty.endpoint.isConfigured, isFalse);
    });
  });
}
