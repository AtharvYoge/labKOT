import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/models/hardware/fleet_device.dart';
import 'package:restaurant_pos/models/hardware/quikot_device_types.dart';
import 'package:restaurant_pos/models/printing/printer_types.dart';
import 'package:restaurant_pos/services/configuration/configuration_service.dart';
import 'package:restaurant_pos/services/hardware/device_fleet_service.dart';
import 'package:restaurant_pos/services/hardware/quikot_device_management_service.dart';
import 'package:restaurant_pos/services/order_service.dart';
import 'package:restaurant_pos/services/printing/printer_management_service.dart';
import 'package:restaurant_pos/studio/studio_section.dart';

import 'support/test_database.dart';

void main() {
  group('FleetDevice models', () {
    test('FleetHealthSummary counts by status and kind', () {
      const rows = [
        FleetDeviceRow(
          ref: FleetDeviceRef(kind: FleetDeviceKind.printer, id: 'p1'),
          displayName: 'A',
          transportLabel: 'USB',
          roleLabel: 'Receipt',
          status: FleetLiveStatus.online,
        ),
        FleetDeviceRow(
          ref: FleetDeviceRef(kind: FleetDeviceKind.quikot, id: 'q1'),
          displayName: 'B',
          transportLabel: 'Sim',
          roleLabel: 'Waiter',
          status: FleetLiveStatus.offline,
        ),
        FleetDeviceRow(
          ref: FleetDeviceRef(kind: FleetDeviceKind.printer, id: 'p2'),
          displayName: 'C',
          transportLabel: 'LAN',
          roleLabel: 'Kitchen',
          status: FleetLiveStatus.error,
        ),
      ];
      final summary = FleetHealthSummary.fromRows(rows);
      expect(summary.printerCount, 2);
      expect(summary.quikotCount, 1);
      expect(summary.online, 1);
      expect(summary.offline, 1);
      expect(summary.error, 1);
      expect(summary.total, 3);
    });

    test('StudioSection.fleet is active', () {
      expect(StudioSection.fleet.isComingSoon, isFalse);
      expect(StudioSectionX.activeSections, contains(StudioSection.fleet));
      expect(StudioSection.fleet.label, 'Device Fleet');
    });
  });

  group('DeviceFleetService', () {
    late DeviceFleetService fleet;

    setUpAll(configureTestDatabase);

    setUp(() async {
      await resetTestDatabase();
      resetHardwareSingletonsForTesting();
      final service =
          OrderService.local(enablePolling: false, resetOnStart: true);
      await service.initialized;
      service.dispose();
      ConfigurationService.resetInstanceForTesting();
      await ConfigurationService.instance.initialize(isOwner: true);

      fleet = DeviceFleetService(
        configuration: ConfigurationService.instance,
        printers: PrinterManagementService.instance,
        quikot: QuikotDeviceManagementService.instance,
      );
    });

    tearDown(() {
      fleet.dispose();
      ConfigurationService.resetInstanceForTesting();
      resetHardwareSingletonsForTesting();
    });

    test('inventory joins printers and QuiKOT from config', () async {
      await ConfigurationService.instance.updatePrinters(
        PrinterPreferences.defaults().remember(
          const SavedPrinter(
            id: 'fleet-receipt',
            displayName: 'Fleet Receipt',
            role: PrinterRole.receipt,
            transport: PrinterTransportKind.simulated,
          ),
        ),
      );
      await ConfigurationService.instance.updateQuikot(
        QuikotDevicePreferences.defaults().remember(
          const SavedQuikotDevice(
            id: 'fleet-quikot',
            displayName: 'Fleet QuiKOT',
            role: QuikotDeviceRole.waiterCall,
            transport: QuikotTransportKind.simulated,
            pairingToken: 'tok',
          ),
        ),
      );

      final rows = fleet.inventory;
      expect(rows, hasLength(2));
      expect(
        rows.map((r) => r.ref.kind),
        containsAll([FleetDeviceKind.printer, FleetDeviceKind.quikot]),
      );
      expect(
        rows.firstWhere((r) => r.isPrinter).displayName,
        'Fleet Receipt',
      );
      expect(
        rows.firstWhere((r) => r.isQuikot).paired,
        isTrue,
      );
      expect(fleet.summary.printerCount, 1);
      expect(fleet.summary.quikotCount, 1);
    });

    test('discoverAll delegates to both registries', () async {
      await fleet.discoverAll();
      expect(PrinterManagementService.instance.discovered, isNotEmpty);
      expect(QuikotDeviceManagementService.instance.discovered, isNotEmpty);
      expect(fleet.isDiscovering, isFalse);
    });

    test('statusFor maps printer and quikot status enums', () async {
      await ConfigurationService.instance.updatePrinters(
        PrinterPreferences.defaults().remember(
          const SavedPrinter(
            id: 'sim-receipt-1',
            displayName: 'Sim Receipt',
            role: PrinterRole.receipt,
          ),
        ),
      );
      await PrinterManagementService.instance.discover();
      final status = fleet.statusFor(
        const FleetDeviceRef(
          kind: FleetDeviceKind.printer,
          id: 'sim-receipt-1',
        ),
      );
      expect(status, FleetLiveStatus.online);
    });

    test('toDiagnostics exposes fleet rollup', () async {
      final diag = fleet.toDiagnostics();
      expect(diag['fleet'], isA<Map>());
      expect((diag['fleet'] as Map)['total'], 0);
    });

    test('connect ensures adapter then connects printer', () async {
      await ConfigurationService.instance.updatePrinters(
        PrinterPreferences.defaults().remember(
          const SavedPrinter(
            id: 'sim-receipt-1',
            displayName: 'Sim Receipt',
            role: PrinterRole.receipt,
            transport: PrinterTransportKind.simulated,
          ),
        ),
      );
      await PrinterManagementService.instance.discover();
      final ref = const FleetDeviceRef(
        kind: FleetDeviceKind.printer,
        id: 'sim-receipt-1',
      );
      await fleet.connect(ref);
      expect(
        PrinterManagementService.instance.connectionStateOf(ref.id),
        isNotNull,
      );
    });
  });
}
