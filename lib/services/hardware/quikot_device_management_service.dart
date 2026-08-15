import 'package:flutter/foundation.dart';

import '../../models/configuration/configuration_sections.dart';
import '../../models/hardware/quikot_device_types.dart';
import '../../models/hardware/quikot_onboarding.dart';
import '../../models/hardware/quikot_protocol.dart';
import '../configuration/configuration_service.dart';
import 'adapters/quikot_device_adapter.dart';
import 'adapters/quikot_device_adapter_factory.dart';
import 'adapters/quikot_device_adapter_registry.dart';
import 'adapters/simulated_esp32_adapter.dart';

/// Transport-agnostic QuiKOT device discovery, pairing, and protocol delivery.
///
/// Preferences persist via [ConfigurationService] / Studio draft. Live
/// discovery, heartbeat, and [QuikotDeviceAdapter] stubs are session-cached
/// here. Onboarding (discover → pair → role → rename → health) builds on the
/// same adapter registry without a separate Runtime path.
class QuikotDeviceManagementService extends ChangeNotifier {
  QuikotDeviceManagementService({
    QuikotDeviceAdapterRegistry? registry,
    ConfigurationService? configuration,
  })  : _registry = registry ?? QuikotDeviceAdapterRegistry(),
        _configuration = configuration ?? ConfigurationService.instance;

  static final QuikotDeviceManagementService instance =
      QuikotDeviceManagementService();

  final QuikotDeviceAdapterRegistry _registry;
  final ConfigurationService _configuration;
  final List<DiscoveredQuikotDevice> _discovered = [];
  final Map<String, QuikotHeartbeat> _heartbeats = {};
  final List<QuikotProtocolMessage> _inboundLog = [];
  bool _discovering = false;

  List<DiscoveredQuikotDevice> get discovered =>
      List.unmodifiable(_discovered);
  bool get isDiscovering => _discovering;
  QuikotDeviceAdapterRegistry get adapters => _registry;
  Map<String, QuikotHeartbeat> get heartbeats =>
      Map.unmodifiable(_heartbeats);
  List<QuikotProtocolMessage> get inboundLog =>
      List.unmodifiable(_inboundLog);

  bool get isQuikotEnabled =>
      _configuration.features.isEnabled('quikotHardware');

  QuikotDevicePreferences get preferences => _configuration.quikot;

  /// Stub scan — registers simulated ESP32 adapters for each discovered device.
  Future<List<DiscoveredQuikotDevice>> discover() async {
    _discovering = true;
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 40));
    final now = DateTime.now();
    final devices = kDebugMode
        ? [
            DiscoveredQuikotDevice(
              id: 'esp32-table-4',
              displayName: 'QuiKOT Table 4 (sim ESP32)',
              transport: QuikotTransportKind.simulated,
              status: QuikotDeviceStatus.online,
              suggestedRole: QuikotDeviceRole.waiterCall,
              firmwareLabel: 'sim-esp32-v0',
              discoveredAt: now,
            ),
            DiscoveredQuikotDevice(
              id: 'esp32-kitchen-a',
              displayName: 'QuiKOT Kitchen A (sim ESP32)',
              transport: QuikotTransportKind.simulated,
              status: QuikotDeviceStatus.online,
              suggestedRole: QuikotDeviceRole.kitchenBump,
              firmwareLabel: 'sim-esp32-v0',
              discoveredAt: now,
            ),
            DiscoveredQuikotDevice(
              id: 'esp32-manager',
              displayName: 'QuiKOT Manager (sim ESP32)',
              transport: QuikotTransportKind.simulated,
              status: QuikotDeviceStatus.online,
              suggestedRole: QuikotDeviceRole.managerAlert,
              firmwareLabel: 'sim-esp32-v0',
              discoveredAt: now,
            ),
            DiscoveredQuikotDevice(
              id: 'esp32-lan-offline',
              displayName: 'QuiKOT LAN (offline stub)',
              transport: QuikotTransportKind.lan,
              status: QuikotDeviceStatus.offline,
              suggestedRole: QuikotDeviceRole.general,
              firmwareLabel: 'sim-esp32-lan',
              discoveredAt: now,
            ),
          ]
        : <DiscoveredQuikotDevice>[];
    _discovered
      ..clear()
      ..addAll(devices);
    // Keep paired/connected adapters across rediscovery.
    for (final device in devices) {
      _registry.putIfAbsent(
        device.id,
        () => QuikotDeviceAdapterFactory.stubFor(
          id: device.id,
          displayName: device.displayName,
          transport: device.transport,
          online: device.status != QuikotDeviceStatus.offline &&
              device.status != QuikotDeviceStatus.error,
        ),
      );
    }
    _discovering = false;
    notifyListeners();
    return discovered;
  }

  DiscoveredQuikotDevice? discoveredById(String id) {
    for (final device in _discovered) {
      if (device.id == id) return device;
    }
    return null;
  }

  QuikotDeviceAdapter ensureAdapter({
    required String id,
    required String displayName,
    required QuikotTransportKind transport,
    bool online = true,
  }) {
    return _registry.putIfAbsent(
      id,
      () => QuikotDeviceAdapterFactory.stubFor(
        id: id,
        displayName: displayName,
        transport: transport,
        online: online,
      ),
    );
  }

  QuikotDeviceAdapter ensureAdapterFor(SavedQuikotDevice device,
      {bool? online}) {
    return ensureAdapter(
      id: device.id,
      displayName: device.displayName,
      transport: device.transport,
      online: online ?? true,
    );
  }

  QuikotDeviceAdapter? adapterFor(String deviceId) => _registry[deviceId];

  QuikotDeviceStatus statusOf(String deviceId) {
    final discovered = discoveredById(deviceId);
    if (discovered != null) return discovered.status;
    final adapter = _registry[deviceId];
    if (adapter == null) return QuikotDeviceStatus.unknown;
    return switch (adapter.connectionState) {
      QuikotConnectionState.connected => QuikotDeviceStatus.online,
      QuikotConnectionState.error => QuikotDeviceStatus.error,
      QuikotConnectionState.connecting ||
      QuikotConnectionState.disconnecting =>
        QuikotDeviceStatus.busy,
      QuikotConnectionState.disconnected => QuikotDeviceStatus.unknown,
    };
  }

  QuikotDeviceCapabilities? capabilitiesOf(String deviceId) {
    return _registry[deviceId]?.capabilities;
  }

  QuikotConnectionState? connectionStateOf(String deviceId) {
    return _registry[deviceId]?.connectionState;
  }

  QuikotPairingState? pairingStateOf(String deviceId) {
    return _registry[deviceId]?.pairingState;
  }

  QuikotHeartbeat? lastHeartbeatOf(String deviceId) => _heartbeats[deviceId];

  Future<void> connect(String deviceId) async {
    final adapter = _requireAdapter(deviceId);
    await adapter.connect();
    notifyListeners();
  }

  Future<void> disconnect(String deviceId) async {
    final adapter = _requireAdapter(deviceId);
    await adapter.disconnect();
    notifyListeners();
  }

  /// Pair a discovered/saved device; optionally persist into preferences.
  Future<SavedQuikotDevice> pairDevice({
    required SavedQuikotDevice device,
    bool persist = true,
  }) async {
    final adapter = ensureAdapterFor(device);
    await adapter.connect();
    final token = await adapter.pair(existingToken: device.pairingToken);
    final paired = device.copyWith(pairingToken: token);
    if (persist && _configuration.isInitialized) {
      // Only owners can write; callers on master should persist.
      try {
        await _configuration.updateQuikot(preferences.remember(paired));
      } catch (_) {
        // Client / uninitialized — keep session adapter only.
      }
    }
    notifyListeners();
    return paired;
  }

  Future<void> unpairDevice(String deviceId, {bool persist = true}) async {
    final adapter = _registry[deviceId];
    if (adapter != null) {
      await adapter.unpair();
    }
    if (persist && _configuration.isInitialized) {
      try {
        await _configuration.updateQuikot(preferences.remove(deviceId));
      } catch (_) {}
    }
    _heartbeats.remove(deviceId);
    notifyListeners();
  }

  /// Assigns a role on a saved device and optionally persists preferences.
  Future<SavedQuikotDevice?> assignDeviceRole({
    required String deviceId,
    required QuikotDeviceRole role,
    bool persist = true,
  }) async {
    final existing = preferences.deviceById(deviceId);
    if (existing == null) {
      final discovered = discoveredById(deviceId);
      if (discovered == null) return null;
      final seeded = discovered.toSaved(role: role);
      ensureAdapterFor(seeded);
      if (persist && _configuration.isInitialized) {
        try {
          await _configuration.updateQuikot(preferences.remember(seeded));
        } catch (_) {}
      }
      notifyListeners();
      return seeded;
    }
    final updated = existing.copyWith(role: role);
    if (persist && _configuration.isInitialized) {
      try {
        await _configuration.updateQuikot(
          preferences.assignRole(deviceId, role),
        );
      } catch (_) {}
    }
    notifyListeners();
    return updated;
  }

  /// Renames a saved device and optionally persists preferences.
  Future<SavedQuikotDevice?> renameDevice({
    required String deviceId,
    required String displayName,
    bool persist = true,
  }) async {
    final existing = preferences.deviceById(deviceId);
    if (existing == null) return null;
    final updated = existing.copyWith(displayName: displayName.trim());
    if (updated.displayName.isEmpty) return existing;
    if (persist && _configuration.isInitialized) {
      try {
        await _configuration.updateQuikot(
          preferences.rename(deviceId, updated.displayName),
        );
      } catch (_) {}
    }
    notifyListeners();
    return updated;
  }

  /// Connect + pair check + heartbeat + command ping (LED clear).
  Future<QuikotHealthReport> verifyHealth(
    String deviceId, {
    Duration heartbeatStale = const Duration(seconds: 30),
  }) async {
    final adapter = _registry[deviceId];
    if (adapter == null) {
      return QuikotHealthReport(
        deviceId: deviceId,
        connected: false,
        paired: false,
        heartbeatOk: false,
        commandOk: false,
        message: 'No adapter — discover or ensureAdapter first',
      );
    }

    var connected = adapter.connectionState.isConnected;
    if (!connected) {
      try {
        await adapter.connect();
        connected = adapter.connectionState.isConnected;
      } catch (e) {
        return QuikotHealthReport(
          deviceId: deviceId,
          connected: false,
          paired: adapter.pairingState.isPaired,
          heartbeatOk: false,
          commandOk: false,
          status: QuikotDeviceStatus.error,
          pairingState: adapter.pairingState,
          message: e.toString(),
        );
      }
    }

    final paired = adapter.pairingState.isPaired ||
        preferences.deviceById(deviceId)?.pairingToken != null;

    QuikotHeartbeat? beat;
    try {
      beat = await heartbeat(deviceId);
    } catch (_) {
      beat = lastHeartbeatOf(deviceId);
    }
    final heartbeatOk =
        beat != null && !beat.isStale(threshold: heartbeatStale);

    var commandOk = false;
    String? ackId;
    String? commandMessage;
    try {
      final delivery = await deliver(
        message: QuikotProtocolMessage.command(
          deviceId: deviceId,
          action: QuikotCommandAction.clearLed,
          payload: const {'reason': 'health_check'},
        ),
      );
      commandOk = delivery.accepted;
      ackId = delivery.ackId;
      commandMessage = delivery.message;
    } catch (e) {
      commandMessage = e.toString();
    }

    final probed = await adapter.probeStatus();
    final healthy = connected && paired && heartbeatOk && commandOk;
    notifyListeners();
    return QuikotHealthReport(
      deviceId: deviceId,
      connected: connected,
      paired: paired,
      heartbeatOk: heartbeatOk,
      commandOk: commandOk,
      status: probed,
      pairingState: adapter.pairingState,
      heartbeat: beat,
      ackId: ackId,
      message: healthy
          ? 'Healthy'
          : 'Failed: ${[
              if (!connected) 'connect',
              if (!paired) 'pair',
              if (!heartbeatOk) 'heartbeat',
              if (!commandOk) 'command',
            ].join(', ')}'
              '${commandMessage != null && !commandOk ? ' ($commandMessage)' : ''}',
    );
  }

  /// Full onboarding: pair discovered device, apply role/name/bindings, verify.
  Future<QuikotOnboardingResult> onboardDiscoveredDevice({
    required DiscoveredQuikotDevice discovered,
    QuikotDeviceRole? role,
    String? displayName,
    int? tableNumber,
    String? stationId,
    bool persist = true,
    bool runHealthCheck = true,
  }) async {
    if (discovered.status == QuikotDeviceStatus.offline ||
        discovered.status == QuikotDeviceStatus.error) {
      return QuikotOnboardingResult(
        device: discovered.toSaved(role: role),
        paired: false,
        message: 'Device is ${discovered.status.label} — cannot onboard',
      );
    }

    var device = discovered.toSaved(role: role).copyWith(
          displayName: (displayName ?? discovered.displayName).trim().isEmpty
              ? discovered.displayName
              : (displayName ?? discovered.displayName).trim(),
          tableNumber: tableNumber,
          stationId: stationId,
        );

    try {
      device = await pairDevice(device: device, persist: persist);
    } catch (e) {
      return QuikotOnboardingResult(
        device: device,
        paired: false,
        message: 'Pair failed: $e',
      );
    }

    if (role != null && device.role != role) {
      device = device.copyWith(role: role);
      if (persist && _configuration.isInitialized) {
        try {
          await _configuration.updateQuikot(
            preferences.remember(device),
          );
        } catch (_) {}
      }
    }

    QuikotHealthReport? health;
    if (runHealthCheck) {
      health = await verifyHealth(device.id);
    }

    notifyListeners();
    return QuikotOnboardingResult(
      device: device,
      paired: device.pairingToken != null,
      health: health,
      message: health == null
          ? 'Paired'
          : (health.isHealthy
              ? 'Onboarded and healthy'
              : 'Paired but health check failed: ${health.message}'),
    );
  }

  /// Deliver a protocol message through the stub adapter.
  Future<QuikotDeliveryResult> deliver({
    required QuikotProtocolMessage message,
    bool connectIfNeeded = true,
  }) async {
    final adapter = _requireAdapter(message.deviceId);
    if (connectIfNeeded && !adapter.connectionState.isConnected) {
      await adapter.connect();
      notifyListeners();
    }
    final result = await adapter.send(message);
    notifyListeners();
    return result;
  }

  /// Retryable delivery — mirrors [KitchenPrintService] attempt loops.
  Future<QuikotDeliveryResult> deliverWithRetry({
    required QuikotProtocolMessage message,
    int maxAttempts = 3,
    bool connectIfNeeded = true,
  }) async {
    QuikotDeliveryResult? last;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      last = await deliver(
        message: message,
        connectIfNeeded: connectIfNeeded,
      );
      if (last.accepted) return last;
      if (attempt < maxAttempts) {
        await Future<void>.delayed(Duration.zero);
      }
    }
    return last ??
        const QuikotDeliveryResult(
          accepted: false,
          wasStub: true,
          message: 'No delivery attempts',
        );
  }

  /// Push operational state to all paired kitchen-bump devices.
  Future<List<QuikotDeliveryResult>> syncStateToKitchenDevices(
    Map<String, dynamic> state,
  ) async {
    final results = <QuikotDeliveryResult>[];
    for (final saved in preferences.devicesForRole(QuikotDeviceRole.kitchenBump)) {
      if (saved.pairingToken == null) continue;
      ensureAdapterFor(saved);
      results.add(
        await deliver(
          message: QuikotProtocolMessage.stateSync(
            deviceId: saved.id,
            state: state,
          ),
        ),
      );
    }
    return results;
  }

  /// Push ticket alert to kitchen devices (after KOT print).
  Future<List<QuikotDeliveryResult>> alertKitchenTicket({
    required String orderId,
    required int tableNumber,
    String? preview,
  }) async {
    final results = <QuikotDeliveryResult>[];
    final targets = preferences.devicesForRole(QuikotDeviceRole.kitchenBump);

    // Session fallback: discovered kitchen-bump role (no string id matching).
    if (targets.isEmpty) {
      for (final device in _discovered) {
        if (device.suggestedRole != QuikotDeviceRole.kitchenBump) continue;
        if (!_registry.contains(device.id)) continue;
        results.add(
          await deliver(
            message: QuikotProtocolMessage.command(
              deviceId: device.id,
              action: QuikotCommandAction.ticketAlert,
              payload: {
                'orderId': orderId,
                'tableNumber': tableNumber,
                if (preview != null) 'preview': preview,
              },
            ),
          ),
        );
      }
      return results;
    }

    for (final saved in targets) {
      ensureAdapterFor(saved);
      results.add(
        await deliver(
          message: QuikotProtocolMessage.command(
            deviceId: saved.id,
            action: QuikotCommandAction.ticketAlert,
            payload: {
              'orderId': orderId,
              'tableNumber': tableNumber,
              if (preview != null) 'preview': preview,
            },
          ),
        ),
      );
    }
    return results;
  }

  /// Record an inbound device event (from simulated ESP32 button, etc.).
  Future<QuikotProtocolMessage> ingestDeviceEvent(
    QuikotProtocolMessage event,
  ) async {
    _inboundLog.insert(0, event);
    if (_inboundLog.length > 100) {
      _inboundLog.removeRange(100, _inboundLog.length);
    }
    if (event.kind == QuikotMessageKind.heartbeat) {
      final beat = event.asHeartbeat();
      if (beat != null) _heartbeats[event.deviceId] = beat;
    }
    notifyListeners();
    return event;
  }

  /// Poll / simulate heartbeat from a stub adapter and record it.
  Future<QuikotHeartbeat?> heartbeat(String deviceId) async {
    final adapter = _requireAdapter(deviceId);
    if (adapter is StubQuikotDeviceAdapter) {
      final message = await adapter.simulateHeartbeat();
      await ingestDeviceEvent(message);
      return _heartbeats[deviceId];
    }
    // Generic path: send a heartbeat probe command envelope.
    final probe = QuikotProtocolMessage.heartbeat(deviceId: deviceId);
    await deliver(message: probe);
    await ingestDeviceEvent(probe);
    return _heartbeats[deviceId];
  }

  /// Heartbeat all connected adapters (session sweep).
  Future<Map<String, QuikotHeartbeat>> heartbeatAll() async {
    final out = <String, QuikotHeartbeat>{};
    for (final adapter in _registry.all) {
      if (!adapter.connectionState.isConnected) continue;
      final beat = await heartbeat(adapter.id);
      if (beat != null) out[adapter.id] = beat;
    }
    return out;
  }

  /// Simulate a button press on a stub ESP32 and ingest the event.
  Future<QuikotProtocolMessage> simulateButtonPress({
    required String deviceId,
    required String action,
    Map<String, dynamic> payload = const {},
  }) async {
    final adapter = _requireAdapter(deviceId);
    if (adapter is! StubQuikotDeviceAdapter) {
      throw StateError('Button simulation requires a stub QuiKOT adapter');
    }
    final event = await adapter.simulateDeviceEvent(
      action: action,
      payload: payload,
    );
    return ingestDeviceEvent(event);
  }

  QuikotDeviceAdapter _requireAdapter(String deviceId) {
    final adapter = _registry[deviceId];
    if (adapter == null) {
      throw StateError(
        'No QuiKOT adapter for "$deviceId". Discover or ensureAdapter first.',
      );
    }
    return adapter;
  }

  @visibleForTesting
  void resetForTesting() {
    _discovered.clear();
    _discovering = false;
    _registry.clear();
    _heartbeats.clear();
    _inboundLog.clear();
  }
}
