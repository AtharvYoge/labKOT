import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/printing/printer_types.dart';
import 'package:restaurant_pos/services/printing/adapters/bluetooth/platform_bluetooth_printer_port.dart';
import 'package:restaurant_pos/services/printing/adapters/lan/fake_lan_printer_port.dart';
import 'package:restaurant_pos/services/printing/adapters/printer_adapter_factory.dart';
import 'package:restaurant_pos/services/printing/adapters/stub_printer_adapters.dart';
import 'package:restaurant_pos/services/printing/adapters/usb/platform_usb_printer_port.dart';
import 'package:restaurant_pos/services/printing/adapters/usb/usb_printer_port.dart';
import 'package:restaurant_pos/services/printing/esc_pos_cash_drawer.dart';
import 'package:restaurant_pos/services/printing/esc_pos_encoder.dart';
import 'package:restaurant_pos/services/printing/printer_management_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('EscPosCashDrawer', () {
    test('pulseCommands emit ESC p m t1 t2', () {
      const pulse = CashDrawerPulse(
        pin: CashDrawerPin.pin2,
        onTimeMs: 50,
        offTimeMs: 200,
      );
      expect(EscPosCashDrawer.pulseCommands(pulse), [0x1B, 0x70, 0x00, 25, 100]);
      expect(
        EscPosCashDrawer.pulseCommands(
          const CashDrawerPulse(pin: CashDrawerPin.pin5),
        ).take(3),
        [0x1B, 0x70, 0x01],
      );
    });

    test('pulseJob prefixes ESC @ initialize', () {
      final bytes = EscPosCashDrawer.pulseJob();
      expect(bytes.take(2), [0x1B, 0x40]);
      expect(bytes.skip(2).take(2), [0x1B, 0x70]);
      expect(EscPosEncoder().encodeCashDrawerPulse(), bytes);
    });

    test('clamps tick values to 0–255', () {
      const long = CashDrawerPulse(onTimeMs: 2000, offTimeMs: -10);
      expect(long.t1, 255);
      expect(long.t2, 0);
    });
  });

  group('PrinterManagementService.openCashDrawer', () {
    late PrinterManagementService management;
    late FakeUsbPrinterPort usbPort;

    setUp(() {
      usbPort = FakeUsbPrinterPort(
        devices: const [
          UsbPrinterDeviceInfo(
            deviceId: 'usb-drawer',
            displayName: 'Drawer USB',
            vendorId: 1,
            productId: 2,
            hasPermission: true,
          ),
        ],
      );
      management = PrinterManagementService(
        usbPort: usbPort,
        lanPort: FakeLanPrinterPort(),
        bluetoothPort: FakeBluetoothPrinterPort(),
      );
      management.resetForTesting();
    });

    tearDown(() {
      management.resetForTesting();
    });

    test('delivers ESC p pulse when capability is present', () async {
      await management.discover();
      final result = await management.openCashDrawer(printerId: 'usb-drawer');
      expect(result.accepted, isTrue);
      expect(result.unsupported, isFalse);
      expect(result.byteCount, greaterThanOrEqualTo(5));
      expect(usbPort.writeCount, 1);
      expect(
        usbPort.writtenByDevice['usb-drawer']!.take(5),
        [0x1B, 0x40, 0x1B, 0x70, 0x00],
      );
      expect(
        management.capabilitiesOf('usb-drawer')?.supportsCashDrawer,
        isTrue,
      );
    });

    test('rejects when capability is false', () async {
      management.ensureAdapter(
        id: 'no-drawer',
        displayName: 'No Drawer',
        transport: PrinterTransportKind.simulated,
      );
      // Replace with a stub that explicitly disables the drawer.
      management.adapters.register(
        StubPrinterAdapter(
          id: 'no-drawer',
          displayName: 'No Drawer',
          transport: PrinterTransportKind.simulated,
          supportsCashDrawer: false,
        ),
      );
      final result = await management.openCashDrawer(printerId: 'no-drawer');
      expect(result.accepted, isFalse);
      expect(result.unsupported, isTrue);
      expect(result.message, contains('not supported'));
    });

    test('production factory adapters declare cash drawer support', () {
      expect(
        PrinterAdapterFactory.create(
          id: 'u',
          displayName: 'U',
          transport: PrinterTransportKind.usb,
          usbPort: FakeUsbPrinterPort(),
        ).capabilities.supportsCashDrawer,
        isTrue,
      );
      expect(
        PrinterAdapterFactory.create(
          id: 'l',
          displayName: 'L',
          transport: PrinterTransportKind.lan,
          host: '10.0.0.1',
          lanPort: FakeLanPrinterPort(),
        ).capabilities.supportsCashDrawer,
        isTrue,
      );
    });
  });
}
