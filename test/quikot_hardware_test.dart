import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/models/hardware/quikot_device_types.dart';
import 'package:restaurant_pos/models/hardware/quikot_protocol.dart';
import 'package:restaurant_pos/models/printing/kitchen_print_job.dart';
import 'package:restaurant_pos/runtime/runtime.dart';
import 'package:restaurant_pos/services/configuration/configuration_service.dart';
import 'package:restaurant_pos/services/hardware/adapters/simulated_esp32_adapter.dart';
import 'package:restaurant_pos/services/hardware/quikot_device_management_service.dart';
import 'package:restaurant_pos/services/hardware/quikot_event_sync_service.dart';
import 'package:restaurant_pos/services/order_service.dart';
import 'package:restaurant_pos/studio/component_registry.dart';
import 'package:restaurant_pos/studio/studio_section.dart';

import 'support/test_database.dart';

void main() {
  group('QuiKOT protocol', () {
    test('command / event / heartbeat serialize round-trip', () {
      final command = QuikotProtocolMessage.command(
        deviceId: 'esp32-kitchen-a',
        action: QuikotCommandAction.ticketAlert,
        payload: {'orderId': 'ord-1', 'tableNumber': 4},
      );
      final restored = QuikotProtocolMessage.fromJson(command.toJson());
      expect(restored.kind, QuikotMessageKind.command);
      expect(restored.action, QuikotCommandAction.ticketAlert);
      expect(restored.payload['tableNumber'], 4);

      final beat = QuikotProtocolMessage.heartbeat(
        deviceId: 'esp32-kitchen-a',
        uptimeMs: 1200,
        rssi: -60,
        firmwareLabel: 'sim-esp32-v0',
      );
      expect(beat.asHeartbeat()!.uptimeMs, 1200);
      expect(beat.asHeartbeat()!.isStale(threshold: const Duration(days: 1)),
          isFalse);
    });
  });

  group('SimulatedEsp32QuikotAdapter', () {
    test('pair, heartbeat, command, and button event stay in-memory', () async {
      final adapter = SimulatedEsp32QuikotAdapter(
        id: 'esp32-table-4',
        displayName: 'QuiKOT Table 4',
      );
      expect(adapter.capabilities.isStub, isTrue);
      expect(adapter.capabilities.firmwareLabel, contains('esp32'));

      await adapter.connect();
      final token = await adapter.pair();
      expect(token, isNotEmpty);
      expect(adapter.pairingState, QuikotPairingState.paired);

      final beat = await adapter.simulateHeartbeat(rssi: -48);
      expect(beat.kind, QuikotMessageKind.heartbeat);

      final delivery = await adapter.send(
        QuikotProtocolMessage.command(
          deviceId: adapter.id,
          action: QuikotCommandAction.setLed,
          payload: {'color': 'red'},
        ),
      );
      expect(delivery.accepted, isTrue);
      expect(delivery.wasStub, isTrue);
      expect(adapter.lastLedState['color'], 'red');

      final event = await adapter.simulateDeviceEvent(
        action: QuikotEventAction.callWaiter,
        payload: {'tableNumber': 4},
      );
      expect(adapter.recentEvents, contains(event));
    });
  });

  group('QuikotDeviceManagementService', () {
    late QuikotDeviceManagementService management;

    setUpAll(configureTestDatabase);

    setUp(() async {
      await resetTestDatabase();
      management = QuikotDeviceManagementService();
      management.resetForTesting();
      QuikotDeviceManagementService.instance.resetForTesting();
      QuikotEventSyncService.instance.resetForTesting();

      final boot =
          OrderService.local(enablePolling: false, resetOnStart: true);
      await boot.initialized;
      boot.dispose();
      await ConfigurationService.instance.initialize(isOwner: true);
    });

    test('discover registers simulated ESP32 adapters', () async {
      final found = await management.discover();
      expect(found.length, greaterThanOrEqualTo(3));
      expect(
        found.any((d) => d.firmwareLabel.contains('esp32')),
        isTrue,
      );
      final kitchen = management.adapterFor('esp32-kitchen-a');
      expect(kitchen, isA<SimulatedEsp32QuikotAdapter>());
      expect(kitchen!.capabilities.supportsHeartbeat, isTrue);
    });

    test('rediscover keeps existing adapters', () async {
      await management.discover();
      final first = management.adapterFor('esp32-kitchen-a');
      expect(first, isNotNull);
      await management.discover();
      expect(
        identical(management.adapterFor('esp32-kitchen-a'), first),
        isTrue,
      );
    });

    test('pairDevice issues token and heartbeat records liveness', () async {
      await management.discover();
      final saved = const SavedQuikotDevice(
        id: 'esp32-kitchen-a',
        displayName: 'QuiKOT Kitchen A (sim ESP32)',
        role: QuikotDeviceRole.kitchenBump,
      );
      final paired = await management.pairDevice(device: saved, persist: true);
      expect(paired.pairingToken, isNotEmpty);
      expect(
        management.pairingStateOf('esp32-kitchen-a'),
        QuikotPairingState.paired,
      );

      final beat = await management.heartbeat('esp32-kitchen-a');
      expect(beat, isNotNull);
      expect(management.lastHeartbeatOf('esp32-kitchen-a'), isNotNull);
      expect(
        ConfigurationService.instance.quikot.deviceById('esp32-kitchen-a'),
        isNotNull,
      );
    });

    test('deliver ticket alert updates stub LED state', () async {
      await management.discover();
      await management.pairDevice(
        device: const SavedQuikotDevice(
          id: 'esp32-kitchen-a',
          displayName: 'Kitchen A',
          role: QuikotDeviceRole.kitchenBump,
        ),
      );
      final results = await management.alertKitchenTicket(
        orderId: 'ord-9',
        tableNumber: 2,
        preview: '2x Burger',
      );
      expect(results, isNotEmpty);
      expect(results.first.accepted, isTrue);
      final adapter =
          management.adapterFor('esp32-kitchen-a')! as StubQuikotDeviceAdapter;
      expect(adapter.lastLedState['orderId'], 'ord-9');
    });
    test('onboardDiscoveredDevice pairs, renames, assigns role, and verifies health',
        () async {
      final found = await management.discover();
      final kitchen = found.firstWhere((d) => d.id == 'esp32-kitchen-a');

      final result = await management.onboardDiscoveredDevice(
        discovered: kitchen,
        role: QuikotDeviceRole.kitchenBump,
        displayName: 'Pass Station A',
        persist: true,
      );

      expect(result.paired, isTrue);
      expect(result.succeeded, isTrue);
      expect(result.device.displayName, 'Pass Station A');
      expect(result.device.role, QuikotDeviceRole.kitchenBump);
      expect(result.device.pairingToken, isNotEmpty);
      expect(result.health, isNotNull);
      expect(result.health!.isHealthy, isTrue);
      expect(result.health!.commandOk, isTrue);
      expect(result.health!.heartbeatOk, isTrue);
      expect(
        ConfigurationService.instance.quikot.deviceById('esp32-kitchen-a'),
        isNotNull,
      );
    });

    test('assignDeviceRole and renameDevice update persisted preferences',
        () async {
      await management.discover();
      await management.pairDevice(
        device: const SavedQuikotDevice(
          id: 'esp32-table-4',
          displayName: 'Table 4',
          role: QuikotDeviceRole.general,
        ),
        persist: true,
      );

      final roleUpdated = await management.assignDeviceRole(
        deviceId: 'esp32-table-4',
        role: QuikotDeviceRole.waiterCall,
      );
      expect(roleUpdated!.role, QuikotDeviceRole.waiterCall);
      expect(
        ConfigurationService.instance.quikot
            .deviceById('esp32-table-4')!
            .role,
        QuikotDeviceRole.waiterCall,
      );

      final renamed = await management.renameDevice(
        deviceId: 'esp32-table-4',
        displayName: 'Patio Table 4',
      );
      expect(renamed!.displayName, 'Patio Table 4');
      expect(
        ConfigurationService.instance.quikot
            .deviceById('esp32-table-4')!
            .displayName,
        'Patio Table 4',
      );
    });

    test('verifyHealth fails when adapter is missing', () async {
      final report = await management.verifyHealth('missing-device');
      expect(report.isHealthy, isFalse);
      expect(report.message, contains('No adapter'));
    });

    test('QuikotDevicePreferences rename and assignRole are immutable updates',
        () {
      const device = SavedQuikotDevice(
        id: 'd1',
        displayName: 'Device',
        role: QuikotDeviceRole.general,
      );
      final prefs = QuikotDevicePreferences.defaults().remember(device);
      final renamed = prefs.rename('d1', 'Front Desk');
      expect(renamed.deviceById('d1')!.displayName, 'Front Desk');
      expect(prefs.deviceById('d1')!.displayName, 'Device');

      final role = renamed.assignRole('d1', QuikotDeviceRole.managerAlert);
      expect(role.deviceById('d1')!.role, QuikotDeviceRole.managerAlert);
    });
  });

  group('QuikotEventSyncService', () {
    late QuikotDeviceManagementService management;
    late QuikotEventSyncService sync;

    setUpAll(configureTestDatabase);

    setUp(() async {
      await resetTestDatabase();
      management = QuikotDeviceManagementService();
      management.resetForTesting();
      QuikotDeviceManagementService.instance.resetForTesting();

      final boot =
          OrderService.local(enablePolling: false, resetOnStart: true);
      await boot.initialized;
      boot.dispose();
      await ConfigurationService.instance.initialize(isOwner: true);

      sync = QuikotEventSyncService(
        devices: management,
        configuration: ConfigurationService.instance,
      );
      sync.resetForTesting();
      QuikotEventSyncService.instance.resetForTesting();
    });

    Future<void> enableQuikot() async {
      final service = ConfigurationService.instance;
      await service.updateFeatures(
        service.features.withFlag('quikotHardware', true),
      );
    }

    test('is no-op when quikotHardware flag is off', () async {
      expect(sync.isEnabled, isFalse);
      final record = await sync.handleDeviceEvent(
        QuikotProtocolMessage.event(
          deviceId: 'esp32-table-4',
          action: QuikotEventAction.callWaiter,
        ),
      );
      expect(record, isNull);
    });

    test('maps call_waiter to workflow.notify and records sync', () async {
      await enableQuikot();
      await management.discover();
      await management.connect('esp32-table-4');

      final record = await sync.handleDeviceEvent(
        QuikotProtocolMessage.event(
          deviceId: 'esp32-table-4',
          action: QuikotEventAction.callWaiter,
          payload: {'tableNumber': 4},
        ),
      );
      expect(record, isNotNull);
      expect(record!.workflowComponentId, 'workflow.notify');
      expect(sync.records, isNotEmpty);
      expect(sync.runtimeExtra()['enabled'], isTrue);
    });

    test('kitchen ticket printed alerts paired bump device', () async {
      await enableQuikot();
      await management.discover();
      await management.pairDevice(
        device: const SavedQuikotDevice(
          id: 'esp32-kitchen-a',
          displayName: 'Kitchen A',
          role: QuikotDeviceRole.kitchenBump,
        ),
      );

      final record = await sync.onKitchenTicketPrinted(
        orderId: 'ord-42',
        tableNumber: 7,
        textPreview: 'KOT',
      );
      expect(record, isNotNull);
      expect(record!.source, 'kitchen_print');
      expect(record.action, QuikotCommandAction.ticketAlert);
    });

    test('void ticket maps to workflow.notify sync record', () async {
      await enableQuikot();
      RuntimeBootstrap.resetForTesting();
      RuntimeBootstrap.ensureInitialized();

      final record = await sync.onKitchenTicketVoided(
        orderId: 'ord-void-1',
        tableNumber: 3,
        ticketKind: KitchenTicketKind.voidTicket,
        textPreview: 'VOID',
        reason: 'guest left',
      );
      expect(record, isNotNull);
      expect(record!.workflowComponentId, 'workflow.notify');
      expect(record.action, 'void');
      expect(record.detail, contains('VOID'));
      expect(record.detail, contains('guest left'));
    });
  });

  group('QuiKOT registry / Studio / feature wiring', () {
    test('workflow quikot components are registered', () {
      expect(ComponentRegistry.find('workflow.quikotEvent'), isNotNull);
      expect(ComponentRegistry.find('workflow.quikotBump'), isNotNull);
      expect(ComponentRegistry.find('workflow.quikotAlert'), isNotNull);
      expect(
        ComponentIdResolver.canonicalize('quikot_bump'),
        'workflow.quikotBump',
      );
      expect(
        ComponentIdResolver.featureKeyFor('workflow.quikotBump'),
        'quikotHardware',
      );
    });

    test('Studio QuiKOT section is active', () {
      expect(StudioSection.quikot.isComingSoon, isFalse);
      expect(StudioSectionX.activeSections, contains(StudioSection.quikot));
      expect(
        StudioSectionX.comingSoonSections,
        isNot(contains(StudioSection.quikot)),
      );
    });

    test('feature flag defaults off and preferences defaults empty', () {
      final features = FeatureConfiguration.defaults();
      expect(features.isEnabled('quikotHardware'), isFalse);
      expect(QuikotDevicePreferences.defaults().devices, isEmpty);
    });
  });
}
