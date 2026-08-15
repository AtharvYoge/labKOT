import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/models/configuration/configuration_snapshot.dart';
import 'package:restaurant_pos/models/printing/print_document.dart';
import 'package:restaurant_pos/models/printing/printer_types.dart';
import 'package:restaurant_pos/services/configuration/configuration_service.dart';
import 'package:restaurant_pos/services/database/configuration_repository.dart';
import 'package:restaurant_pos/services/order_service.dart';
import 'package:restaurant_pos/services/printing/adapters/bluetooth/bluetooth_printer_adapter.dart';
import 'package:restaurant_pos/services/printing/adapters/bluetooth/bluetooth_printer_port.dart';
import 'package:restaurant_pos/services/printing/adapters/bluetooth/platform_bluetooth_printer_port.dart';
import 'package:restaurant_pos/services/printing/adapters/lan/fake_lan_printer_port.dart';
import 'package:restaurant_pos/services/printing/adapters/lan/lan_printer_adapter.dart';
import 'package:restaurant_pos/services/printing/adapters/printer_adapter.dart';
import 'package:restaurant_pos/services/printing/adapters/printer_adapter_factory.dart';
import 'package:restaurant_pos/services/printing/adapters/stub_printer_adapters.dart';
import 'package:restaurant_pos/services/printing/adapters/usb/platform_usb_printer_port.dart';
import 'package:restaurant_pos/services/printing/adapters/usb/usb_printer_adapter.dart';
import 'package:restaurant_pos/services/printing/adapters/usb/usb_printer_port.dart';
import 'package:restaurant_pos/services/printing/printer_management_service.dart';
import 'package:restaurant_pos/studio/studio_section.dart';

import 'support/test_database.dart';

void main() {
  group('PrinterAdapterFactory', () {
    test('create builds production USB / LAN / Bluetooth adapters', () {
      expect(
        PrinterAdapterFactory.create(
          id: 'u',
          displayName: 'U',
          transport: PrinterTransportKind.usb,
          usbPort: FakeUsbPrinterPort(),
        ),
        isA<UsbPrinterAdapter>(),
      );
      expect(
        PrinterAdapterFactory.create(
          id: 'l',
          displayName: 'L',
          transport: PrinterTransportKind.lan,
          host: '10.0.0.1',
          lanPort: FakeLanPrinterPort(),
        ),
        isA<LanPrinterAdapter>(),
      );
      expect(
        PrinterAdapterFactory.create(
          id: 'b',
          displayName: 'B',
          transport: PrinterTransportKind.bluetooth,
          bluetoothAddress: 'AA:BB:CC:DD:EE:FF',
          bluetoothPort: FakeBluetoothPrinterPort(),
        ),
        isA<BluetoothPrinterAdapter>(),
      );
      expect(
        PrinterAdapterFactory.create(
          id: 's',
          displayName: 'S',
          transport: PrinterTransportKind.simulated,
        ),
        isA<StubSimulatedPrinterAdapter>(),
      );
    });

    test('stubFor still builds USB / LAN / Bluetooth stubs for tests', () {
      expect(
        PrinterAdapterFactory.stubFor(
          id: 'u',
          displayName: 'U',
          transport: PrinterTransportKind.usb,
        ),
        isA<StubUsbPrinterAdapter>(),
      );
      expect(
        PrinterAdapterFactory.stubFor(
          id: 'l',
          displayName: 'L',
          transport: PrinterTransportKind.lan,
        ),
        isA<StubLanPrinterAdapter>(),
      );
      expect(
        PrinterAdapterFactory.stubFor(
          id: 'b',
          displayName: 'B',
          transport: PrinterTransportKind.bluetooth,
        ),
        isA<StubBluetoothPrinterAdapter>(),
      );
    });
  });

  group('PrinterPreferences', () {
    test('defaults and JSON round-trip', () {
      final original = PrinterPreferences.defaults().remember(
        const SavedPrinter(
          id: 'sim-receipt-1',
          displayName: 'Front Counter',
          role: PrinterRole.receipt,
        ),
      ).remember(
        const SavedPrinter(
          id: 'sim-kitchen-1',
          displayName: 'Expo',
          role: PrinterRole.kitchen,
          transport: PrinterTransportKind.lan,
          charactersPerLine: 42,
          host: '10.0.0.8',
          port: 9100,
        ),
      ).remember(
        const SavedPrinter(
          id: 'bt-AA:BB:CC:DD:EE:FF',
          displayName: 'Patio BT',
          role: PrinterRole.kitchen,
          transport: PrinterTransportKind.bluetooth,
          bluetoothAddress: 'AA:BB:CC:DD:EE:FF',
        ),
      );
      expect(original.defaultReceiptPrinterId, 'sim-receipt-1');
      expect(original.defaultKitchenPrinterId, 'sim-kitchen-1');
      expect(original.printerById('sim-kitchen-1')!.host, '10.0.0.8');
      expect(original.printerById('sim-kitchen-1')!.effectivePort, 9100);
      expect(
        original.printerById('bt-AA:BB:CC:DD:EE:FF')!.bluetoothAddress,
        'AA:BB:CC:DD:EE:FF',
      );

      final restored = PrinterPreferences.fromJson(original.toJson());
      expect(restored, original);
      expect(ConfigurationSectionKey.all, contains('printers'));
    });

    test('missing JSON yields empty defaults', () {
      final prefs = PrinterPreferences.fromJson({});
      expect(prefs.printers, isEmpty);
      expect(prefs.defaultReceiptPrinterId, isNull);
      expect(prefs.autoDiscoverOnLaunch, isFalse);
    });

    test('setDefault / assignRole / remove keep defaults consistent', () {
      var prefs = PrinterPreferences.defaults()
          .remember(
            const SavedPrinter(
              id: 'a',
              displayName: 'A',
              role: PrinterRole.receipt,
            ),
          )
          .remember(
            const SavedPrinter(
              id: 'b',
              displayName: 'B',
              role: PrinterRole.kitchen,
            ),
          );
      expect(prefs.defaultReceiptPrinterId, 'a');

      prefs = prefs.assignRole('a', PrinterRole.kitchen);
      expect(prefs.printerById('a')!.role, PrinterRole.kitchen);
      expect(prefs.defaultReceiptPrinterId, isNull);

      prefs = prefs.setDefault(role: PrinterRole.kitchen, printerId: 'a');
      expect(prefs.defaultKitchenPrinterId, 'a');

      prefs = prefs.remove('a');
      expect(prefs.printerById('a'), isNull);
      expect(prefs.defaultKitchenPrinterId, isNull);
    });

    test('setDefault ignores unknown ids', () {
      final prefs = PrinterPreferences.defaults().setDefault(
        role: PrinterRole.receipt,
        printerId: 'missing',
      );
      expect(prefs.defaultReceiptPrinterId, isNull);
    });
  });

  group('PrinterManagementService', () {
    late PrinterManagementService management;
    late FakeUsbPrinterPort usbPort;
    late FakeLanPrinterPort lanPort;
    late FakeBluetoothPrinterPort bluetoothPort;

    setUp(() {
      usbPort = FakeUsbPrinterPort(
        devices: const [
          UsbPrinterDeviceInfo(
            deviceId: 'usb-4b43-0e15-fake',
            displayName: 'Fake ESC/POS USB',
            vendorId: 0x4b43,
            productId: 0x0e15,
            hasPermission: true,
          ),
        ],
      );
      lanPort = FakeLanPrinterPort(reachable: false, failOpen: true);
      bluetoothPort = FakeBluetoothPrinterPort(
        devices: const [
          BluetoothPrinterDeviceInfo(
            address: 'AA:BB:CC:DD:EE:FF',
            displayName: 'Fake ESC/POS BT',
            bonded: true,
          ),
        ],
      );
      management = PrinterManagementService(
        usbPort: usbPort,
        lanPort: lanPort,
        bluetoothPort: bluetoothPort,
      );
      management.resetForTesting();
    });

    test('discover returns simulated devices plus platform USB / Bluetooth',
        () async {
      expect(management.discovered, isEmpty);
      final found = await management.discover();
      expect(found, hasLength(5));
      expect(found.map((p) => p.id), contains('sim-receipt-1'));
      expect(found.map((p) => p.id), contains('sim-kitchen-1'));
      expect(found.map((p) => p.id), contains('usb-4b43-0e15-fake'));
      expect(found.map((p) => p.id), contains('bt-AA:BB:CC:DD:EE:FF'));
      expect(found.map((p) => p.id), isNot(contains('sim-bt-1')));
      expect(found.map((p) => p.id), isNot(contains('sim-usb-1')));
      expect(
        management.statusOf('sim-receipt-1'),
        PrinterStatus.ready,
      );
      expect(
        management.statusOf('sim-lan-offline'),
        PrinterStatus.offline,
      );
      expect(management.statusOf('unknown-id'), PrinterStatus.unknown);
      expect(management.adapters.length, 5);
      expect(
        management.adapterFor('usb-4b43-0e15-fake'),
        isA<UsbPrinterAdapter>(),
      );
      expect(
        management.adapterFor('usb-4b43-0e15-fake')?.capabilities.isStub,
        isFalse,
      );
      expect(
        management.adapterFor('bt-AA:BB:CC:DD:EE:FF'),
        isA<BluetoothPrinterAdapter>(),
      );
      expect(
        management.adapterFor('bt-AA:BB:CC:DD:EE:FF')?.capabilities.isStub,
        isFalse,
      );
      expect(
        (management.adapterFor('bt-AA:BB:CC:DD:EE:FF')!
                as BluetoothPrinterAdapter)
            .address,
        'AA:BB:CC:DD:EE:FF',
      );
      expect(
        management.adapterFor('sim-lan-offline'),
        isA<LanPrinterAdapter>(),
      );
      expect(
        management.adapterFor('sim-lan-offline')?.capabilities.isStub,
        isFalse,
      );
      expect(
        (management.adapterFor('sim-lan-offline')! as LanPrinterAdapter).host,
        '192.0.2.1',
      );
      expect(
        management.capabilitiesOf('sim-lan-offline')?.isStub,
        isFalse,
      );
    });

    test('discover keeps BT placeholder when no Bluetooth devices', () async {
      bluetoothPort.devices.clear();
      final found = await management.discover();
      expect(found.map((p) => p.id), contains('sim-bt-1'));
      expect(management.statusOf('sim-bt-1'), PrinterStatus.offline);
      expect(
        management.adapterFor('sim-bt-1'),
        isA<BluetoothPrinterAdapter>(),
      );
    });

    test('rediscover keeps live adapters and production timeouts', () async {
      await management.discover();
      await management.connect('usb-4b43-0e15-fake');
      final first = management.adapterFor('usb-4b43-0e15-fake');
      final lan = management.adapterFor('sim-lan-offline')! as LanPrinterAdapter;
      expect(lan.connectTimeout, const Duration(seconds: 5));

      await management.discover();
      expect(
        identical(management.adapterFor('usb-4b43-0e15-fake'), first),
        isTrue,
      );
      expect(
        management.connectionStateOf('usb-4b43-0e15-fake'),
        PrinterConnectionState.connected,
      );
    });

    test('testPrint encodes ESC/POS without I/O', () {
      final result = management.testPrint(
        printerId: 'sim-receipt-1',
        displayName: 'Simulated Receipt Printer',
        jobKind: PrintJobKind.receipt,
      );
      expect(result.byteCount, greaterThan(20));
      expect(result.bytes.take(2), [0x1B, 0x40]);
      expect(result.bytes, containsAllInOrder([0x1D, 0x56, 0x01]));
      expect(result.textPreview, contains('TEST PRINT'));
      expect(result.textPreview, contains('sim-receipt-1'));
    });

    test('USB adapter connect / write / disconnect delivers ESC/POS', () async {
      await management.discover();
      final usb = management.adapterFor('usb-4b43-0e15-fake')!;
      expect(usb.connectionState, PrinterConnectionState.disconnected);
      expect(usb.capabilities.isStub, isFalse);

      await management.connect('usb-4b43-0e15-fake');
      expect(
        management.connectionStateOf('usb-4b43-0e15-fake'),
        PrinterConnectionState.connected,
      );

      final encoded = management.testPrint(
        printerId: 'usb-4b43-0e15-fake',
        displayName: usb.displayName,
      );
      final write = await management.deliverEscPos(
        printerId: 'usb-4b43-0e15-fake',
        bytes: encoded.bytes,
        connectIfNeeded: false,
      );
      expect(write.accepted, isTrue);
      expect(write.wasStub, isFalse);
      expect(write.byteCount, encoded.byteCount);
      expect(usbPort.writeCount, 1);
      expect(
        usbPort.writtenByDevice['usb-4b43-0e15-fake']!.take(2),
        [0x1B, 0x40],
      );

      await management.disconnect('usb-4b43-0e15-fake');
      expect(
        management.connectionStateOf('usb-4b43-0e15-fake'),
        PrinterConnectionState.disconnected,
      );
    });

    test('Bluetooth adapter connect / write delivers ESC/POS', () async {
      await management.discover();
      const id = 'bt-AA:BB:CC:DD:EE:FF';
      await management.connect(id);
      expect(
        management.connectionStateOf(id),
        PrinterConnectionState.connected,
      );

      final encoded = management.testPrint(
        printerId: id,
        displayName: 'Fake ESC/POS BT',
      );
      final write = await management.deliverEscPos(
        printerId: id,
        bytes: encoded.bytes,
        connectIfNeeded: false,
      );
      expect(write.accepted, isTrue);
      expect(write.wasStub, isFalse);
      expect(bluetoothPort.writeCount, 1);
      expect(
        bluetoothPort.writtenByAddress['AA:BB:CC:DD:EE:FF']!.take(2),
        [0x1B, 0x40],
      );
    });

    test('testPrintAndDeliver connects Bluetooth and accepts bytes', () async {
      final result = await management.testPrintAndDeliver(
        printerId: 'bt-AA:BB:CC:DD:EE:FF',
        displayName: 'Fake ESC/POS BT',
        transport: PrinterTransportKind.bluetooth,
        bluetoothAddress: 'AA:BB:CC:DD:EE:FF',
      );
      expect(result.accepted, isTrue);
      expect(result.delivery.wasStub, isFalse);
      expect(result.encoded.bytes.take(2), [0x1B, 0x40]);
      expect(
        management.connectionStateOf('bt-AA:BB:CC:DD:EE:FF'),
        PrinterConnectionState.connected,
      );
      expect(bluetoothPort.writeCount, 1);
    });

    test('offline LAN connect fails; ensureAdapterFor USB / LAN / Bluetooth',
        () async {
      await management.discover();
      expect(
        () => management.connect('sim-lan-offline'),
        throwsA(isA<StateError>()),
      );

      usbPort.devices.add(
        const UsbPrinterDeviceInfo(
          deviceId: 'custom-usb',
          displayName: 'Custom USB',
          vendorId: 1,
          productId: 2,
          hasPermission: true,
        ),
      );
      const savedUsb = SavedPrinter(
        id: 'custom-usb',
        displayName: 'Custom USB',
        role: PrinterRole.receipt,
        transport: PrinterTransportKind.usb,
      );
      final usb = management.ensureAdapterFor(savedUsb);
      expect(usb, isA<UsbPrinterAdapter>());
      await management.connect('custom-usb');
      expect(
        management.connectionStateOf('custom-usb')?.isConnected,
        isTrue,
      );

      lanPort.reachable = true;
      lanPort.failOpen = false;
      const savedLan = SavedPrinter(
        id: 'custom-lan',
        displayName: 'Custom LAN',
        role: PrinterRole.kitchen,
        transport: PrinterTransportKind.lan,
        host: '10.0.0.20',
        port: 9100,
        charactersPerLine: 42,
      );
      final lan = management.ensureAdapterFor(savedLan);
      expect(lan, isA<LanPrinterAdapter>());
      expect((lan as LanPrinterAdapter).host, '10.0.0.20');
      await management.connect('custom-lan');
      final encoded = management.testPrint(
        printerId: 'custom-lan',
        displayName: 'Custom LAN',
      );
      final write = await management.deliverEscPos(
        printerId: 'custom-lan',
        bytes: encoded.bytes,
        connectIfNeeded: false,
      );
      expect(write.accepted, isTrue);
      expect(write.wasStub, isFalse);
      expect(lanPort.writeCount, 1);

      const savedBt = SavedPrinter(
        id: 'bt-11:22:33:44:55:66',
        displayName: 'Custom BT',
        role: PrinterRole.kitchen,
        transport: PrinterTransportKind.bluetooth,
        bluetoothAddress: '11:22:33:44:55:66',
      );
      bluetoothPort.devices.add(
        const BluetoothPrinterDeviceInfo(
          address: '11:22:33:44:55:66',
          displayName: 'Custom BT',
          bonded: true,
        ),
      );
      final bt = management.ensureAdapterFor(savedBt);
      expect(bt, isA<BluetoothPrinterAdapter>());
      expect((bt as BluetoothPrinterAdapter).address, '11:22:33:44:55:66');
      await management.connect('bt-11:22:33:44:55:66');
      expect(
        management.connectionStateOf('bt-11:22:33:44:55:66')?.isConnected,
        isTrue,
      );
    });
  });

  group('ConfigurationService.updatePrinters', () {
    setUpAll(configureTestDatabase);

    setUp(() async {
      await resetTestDatabase();
      PrinterManagementService.instance.resetForTesting();
    });

    test('persists preferences and bumps version', () async {
      final boot =
          OrderService.local(enablePolling: false, resetOnStart: true);
      await boot.initialized;
      boot.dispose();
      await ConfigurationService.instance.initialize(isOwner: true);

      final service = ConfigurationService.instance;
      expect(service.printers.printers, isEmpty);

      final before = service.configurationVersion;
      final next = PrinterPreferences.defaults().remember(
        const SavedPrinter(
          id: 'sim-receipt-1',
          displayName: 'Simulated Receipt Printer',
          role: PrinterRole.receipt,
        ),
      );
      final saved = await service.updatePrinters(next);
      expect(saved.configurationVersion, before + 1);
      expect(service.printers.defaultReceiptPrinterId, 'sim-receipt-1');

      final reloaded = await ConfigurationRepository().loadSnapshot();
      expect(reloaded.printers, next);

      final draft = service.snapshot.copyWith(
        printers: service.printers.remember(
          const SavedPrinter(
            id: 'sim-kitchen-1',
            displayName: 'Simulated Kitchen Printer',
            role: PrinterRole.kitchen,
          ),
        ),
      );
      final committed = await service.commitSnapshot(draft);
      expect(committed.printers.printers, hasLength(2));
      expect(committed.printers.defaultKitchenPrinterId, 'sim-kitchen-1');
    });
  });

  group('StudioSection.printers', () {
    test('is active after Step 7.3', () {
      expect(StudioSection.printers.isComingSoon, isFalse);
      expect(StudioSectionX.activeSections, contains(StudioSection.printers));
      expect(
        StudioSectionX.comingSoonSections,
        isNot(contains(StudioSection.printers)),
      );
    });
  });

  group('ConfigurationSnapshot printers section', () {
    test('defaults include empty printers prefs', () {
      final snapshot = ConfigurationSnapshot.defaults();
      expect(snapshot.printers, PrinterPreferences.defaults());
      final restored = ConfigurationSnapshot.fromJson(snapshot.toJson());
      expect(restored.printers, snapshot.printers);
    });
  });
}
