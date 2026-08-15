import 'package:flutter/foundation.dart';

import '../../models/hardware/quikot_device_types.dart';
import '../../models/hardware/quikot_protocol.dart';
import '../../models/order_model.dart';
import '../../models/printing/kitchen_print_job.dart';
import '../../runtime/runtime_engine.dart';
import '../configuration/configuration_service.dart';
import '../network/network_debug_log.dart';
import '../network/websocket_service.dart';
import '../printing/kitchen_print_service.dart';
import 'adapters/quikot_device_adapter.dart';
import 'device_fleet_service.dart';
import 'quikot_device_management_service.dart';

/// Session log entry bridging QuiKOT events ↔ Workflow / Order / Print.
class QuikotSyncRecord {
  const QuikotSyncRecord({
    required this.id,
    required this.at,
    required this.source,
    required this.action,
    this.deviceId,
    this.orderId,
    this.workflowComponentId,
    this.detail,
  });

  final String id;
  final DateTime at;
  final String source;
  final String action;
  final String? deviceId;
  final String? orderId;
  final String? workflowComponentId;
  final String? detail;
}

/// Synchronizes QuiKOT device events with existing Runtime / Workflow /
/// printing pipelines — without redesigning those surfaces.
///
/// - Device → app: maps button events to workflow component ids + WS broadcast
/// - App → device: after KOT print / order mutations, pushes stateSync commands
/// - Runtime: exposes recent records for [RenderContext.extra] consumers
class QuikotEventSyncService extends ChangeNotifier {
  QuikotEventSyncService({
    QuikotDeviceManagementService? devices,
    ConfigurationService? configuration,
    KitchenPrintService? kitchenPrint,
  })  : _devices = devices ?? QuikotDeviceManagementService.instance,
        _configuration = configuration ?? ConfigurationService.instance,
        _kitchenPrint = kitchenPrint ?? KitchenPrintService.instance;

  static final QuikotEventSyncService instance = QuikotEventSyncService();

  final QuikotDeviceManagementService _devices;
  final ConfigurationService _configuration;
  final KitchenPrintService _kitchenPrint;
  final List<QuikotSyncRecord> _records = [];

  List<QuikotSyncRecord> get records => List.unmodifiable(_records);

  bool get isEnabled => _configuration.features.isEnabled('quikotHardware');

  /// Snapshot suitable for diagnostics and [RenderContext.extra] (`quikotSync`).
  ///
  /// Step 7.7 acceptance uses this as the stable hardware status bag; surfaces
  /// may merge it into [RenderContext.extra] without changing Runtime shape.
  Map<String, Object?> runtimeExtra() => {
        'enabled': isEnabled,
        'pairedCount': _devices.preferences.devices.length,
        'onlineCount': [
          for (final adapter in _devices.adapters.all)
            if (adapter.connectionState.isConnected) adapter.id,
        ].length,
        'recentActions': [
          for (final r in _records.take(8)) r.action,
        ],
        'lastHeartbeatAgesMs': {
          for (final entry in _devices.heartbeats.entries)
            entry.key: entry.value.age().inMilliseconds,
        },
        // Read-only fleet rollup (same config inventory; no new registry).
        ...DeviceFleetService.instance.toDiagnostics(),
      };

  /// Handle an inbound QuiKOT event (call waiter, bump, manager alert).
  Future<QuikotSyncRecord?> handleDeviceEvent(
    QuikotProtocolMessage event, {
    OrderModel? orderHint,
  }) async {
    if (!isEnabled) return null;
    if (event.kind != QuikotMessageKind.event) {
      await _devices.ingestDeviceEvent(event);
      return null;
    }

    await _devices.ingestDeviceEvent(event);

    final workflowComponentId = switch (event.action) {
      QuikotEventAction.callWaiter => 'workflow.notify',
      QuikotEventAction.bumpTicket ||
      QuikotEventAction.ackTicket =>
        'workflow.quikotBump',
      QuikotEventAction.managerAlert => 'workflow.quikotAlert',
      _ => 'workflow.quikotEvent',
    };

    final record = _append(
      source: 'device',
      action: event.action ?? 'event',
      deviceId: event.deviceId,
      orderId: orderHint?.orderId ?? event.payload['orderId']?.toString(),
      workflowComponentId: workflowComponentId,
      detail: event.payload.toString(),
    );

    WebSocketService.instance.broadcastHardwareEvent(
      deviceId: event.deviceId,
      action: event.action ?? 'event',
      payload: event.toJson(),
    );

    // Touch WorkflowRuntime resolve path so hardware stays on the existing
    // Configuration → Runtime graph (execute remains a no-op by design).
    _resolveWorkflowNotify(workflowComponentId, action: event.action);

    return record;
  }

  /// After a successful kitchen print — alert paired kitchen QuiKOT devices.
  Future<QuikotSyncRecord?> onKitchenTicketPrinted({
    required String orderId,
    required int tableNumber,
    String? textPreview,
  }) async {
    if (!isEnabled) return null;
    try {
      final results = await _devices.alertKitchenTicket(
        orderId: orderId,
        tableNumber: tableNumber,
        preview: textPreview,
      );
      if (results.isEmpty) return null;
      final accepted = results.where((r) => r.accepted).length;
      return _append(
        source: 'kitchen_print',
        action: QuikotCommandAction.ticketAlert,
        orderId: orderId,
        detail: 'alerted $accepted/${results.length} QuiKOT kitchen devices',
      );
    } catch (e, st) {
      NetworkDebugLog.error(
        'QuiKOT kitchen ticket alert failed',
        error: e,
        stackTrace: st,
      );
      return null;
    }
  }

  /// After VOID/CANCEL kitchen print — resolve `workflow.notify` + alert devices.
  ///
  /// Does not add Runtime execute handlers; mirrors [handleDeviceEvent] resolve.
  Future<QuikotSyncRecord?> onKitchenTicketVoided({
    required String orderId,
    required int tableNumber,
    required KitchenTicketKind ticketKind,
    String? textPreview,
    String? reason,
  }) async {
    const workflowComponentId = 'workflow.notify';
    final label = ticketKind.headerLabel;
    final detailParts = <String>[
      '$label Table $tableNumber #$orderId',
      if (reason != null && reason.trim().isNotEmpty) reason.trim(),
    ];
    final detail = detailParts.join(' — ');

    // Always record the workflow touch when quikotHardware is on; device alert
    // is best-effort and may yield no targets.
    if (!isEnabled) return null;

    _resolveWorkflowNotify(workflowComponentId, action: label);

    try {
      await _devices.alertKitchenTicket(
        orderId: orderId,
        tableNumber: tableNumber,
        preview: textPreview ?? label,
      );
    } catch (e, st) {
      NetworkDebugLog.error(
        'QuiKOT kitchen $label alert failed',
        error: e,
        stackTrace: st,
      );
    }

    return _append(
      source: 'kitchen_print',
      action: label.toLowerCase(),
      orderId: orderId,
      workflowComponentId: workflowComponentId,
      detail: detail,
    );
  }

  void _resolveWorkflowNotify(String workflowComponentId, {String? action}) {
    try {
      final engine = RuntimeEngine.instance;
      final graph = engine.workflow.resolve(_configuration.workflow);
      final hasNotify = graph.nodes.values.any(
        (n) =>
            n.componentId == 'workflow.notify' ||
            n.componentId == workflowComponentId,
      );
      if (hasNotify || graph.isEmpty) {
        NetworkDebugLog.sync(
          'QuiKOT ${action ?? 'event'} → $workflowComponentId '
          '(workflow nodes=${graph.nodes.length})',
        );
      }
    } catch (e, st) {
      NetworkDebugLog.error(
        'QuiKOT workflow resolve skipped',
        error: e,
        stackTrace: st,
      );
    }
  }

  /// Push a coarse operations state sync to kitchen devices.
  Future<QuikotSyncRecord?> syncKitchenState({
    required int activeTicketCount,
    String reason = 'state_changed',
  }) async {
    if (!isEnabled) return null;
    try {
      final results = await _devices.syncStateToKitchenDevices({
        'activeTicketCount': activeTicketCount,
        'reason': reason,
        'kitchenJobs': _kitchenPrint.activeJobs.length,
      });
      if (results.isEmpty) return null;
      return _append(
        source: 'order_service',
        action: 'state_sync',
        detail: 'synced ${results.length} kitchen devices ($reason)',
      );
    } catch (e, st) {
      NetworkDebugLog.error(
        'QuiKOT state sync failed',
        error: e,
        stackTrace: st,
      );
      return null;
    }
  }

  /// Notify waiter-call devices that a table requested attention (app→device).
  Future<QuikotSyncRecord?> notifyWaiterCallDevices({
    required int tableNumber,
    String reason = 'bill_requested',
  }) async {
    if (!isEnabled) return null;
    final results = <QuikotDeliveryResult>[];
    for (final saved
        in _devices.preferences.devicesForRole(QuikotDeviceRole.waiterCall)) {
      if (saved.tableNumber != null && saved.tableNumber != tableNumber) {
        continue;
      }
      _devices.ensureAdapterFor(saved);
      results.add(
        await _devices.deliver(
          message: QuikotProtocolMessage.command(
            deviceId: saved.id,
            action: QuikotCommandAction.setLed,
            payload: {
              'color': 'red',
              'tableNumber': tableNumber,
              'reason': reason,
            },
          ),
        ),
      );
    }
    if (results.isEmpty) return null;
    return _append(
      source: 'order_service',
      action: QuikotCommandAction.setLed,
      detail: 'waiter-call LED for table $tableNumber ($reason)',
    );
  }

  QuikotSyncRecord _append({
    required String source,
    required String action,
    String? deviceId,
    String? orderId,
    String? workflowComponentId,
    String? detail,
  }) {
    final record = QuikotSyncRecord(
      id: 'sync-${DateTime.now().microsecondsSinceEpoch}',
      at: DateTime.now(),
      source: source,
      action: action,
      deviceId: deviceId,
      orderId: orderId,
      workflowComponentId: workflowComponentId,
      detail: detail,
    );
    _records.insert(0, record);
    if (_records.length > 80) {
      _records.removeRange(80, _records.length);
    }
    notifyListeners();
    return record;
  }

  @visibleForTesting
  void resetForTesting() {
    _records.clear();
  }
}
