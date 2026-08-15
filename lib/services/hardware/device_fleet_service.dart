import 'package:flutter/foundation.dart';

import '../../models/configuration/configuration_sections.dart';
import '../../models/hardware/fleet_device.dart';
import '../../models/hardware/quikot_device_types.dart';
import '../../models/hardware/quikot_onboarding.dart';
import '../../models/printing/print_document.dart';
import '../../models/printing/printer_types.dart';
import '../configuration/configuration_service.dart';
import '../printing/printer_management_service.dart';
import 'quikot_device_management_service.dart';

/// Centralized device fleet facade over printer + QuiKOT registries.
///
/// Does not own adapters or persistence. Inventory comes from
/// [ConfigurationService] preferences; live status/connect/test/health
/// delegate to [PrinterManagementService] and [QuikotDeviceManagementService].
class DeviceFleetService extends ChangeNotifier {
  DeviceFleetService({
    ConfigurationService? configuration,
    PrinterManagementService? printers,
    QuikotDeviceManagementService? quikot,
  })  : _configuration = configuration ?? ConfigurationService.instance,
        _printers = printers ?? PrinterManagementService.instance,
        _quikot = quikot ?? QuikotDeviceManagementService.instance {
    _configuration.addListener(_onChanged);
    _printers.addListener(_onChanged);
    _quikot.addListener(_onChanged);
  }

  static final DeviceFleetService instance = DeviceFleetService();

  final ConfigurationService _configuration;
  final PrinterManagementService _printers;
  final QuikotDeviceManagementService _quikot;
  bool _discovering = false;

  bool get isDiscovering =>
      _discovering || _printers.isDiscovering || _quikot.isDiscovering;

  PrinterPreferences get printerPreferences => _configuration.printers;
  QuikotDevicePreferences get quikotPreferences => _configuration.quikot;

  /// Joined inventory from config-backed registries.
  List<FleetDeviceRow> get inventory {
    final printers = printerPreferences;
    final quikot = quikotPreferences;
    final rows = <FleetDeviceRow>[
      for (final printer in printers.printers)
        FleetDeviceRow(
          ref: FleetDeviceRef(kind: FleetDeviceKind.printer, id: printer.id),
          displayName: printer.displayName,
          transportLabel: printer.transport.label,
          roleLabel: printer.role.label,
          status: FleetLiveStatusX.fromPrinter(_printers.statusOf(printer.id)),
          isDefaultReceipt: printers.defaultReceiptPrinterId == printer.id,
          isDefaultKitchen: printers.defaultKitchenPrinterId == printer.id,
          stationId: printer.stationId,
          detail: _printerDetail(printer),
        ),
      for (final device in quikot.devices)
        FleetDeviceRow(
          ref: FleetDeviceRef(kind: FleetDeviceKind.quikot, id: device.id),
          displayName: device.displayName,
          transportLabel: device.transport.label,
          roleLabel: device.role.label,
          status: FleetLiveStatusX.fromQuikot(_quikot.statusOf(device.id)),
          stationId: device.stationId,
          tableNumber: device.tableNumber,
          paired: (device.pairingToken != null &&
                  device.pairingToken!.trim().isNotEmpty) ||
              (_quikot.pairingStateOf(device.id)?.isPaired ?? false),
          detail: _quikotDetail(device),
        ),
    ];
    rows.sort((a, b) {
      final kind = a.ref.kind.index.compareTo(b.ref.kind.index);
      if (kind != 0) return kind;
      return a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
    });
    return rows;
  }

  FleetHealthSummary get summary => FleetHealthSummary.fromRows(inventory);

  FleetDeviceRow? rowFor(FleetDeviceRef ref) {
    for (final row in inventory) {
      if (row.ref == ref) return row;
    }
    return null;
  }

  FleetLiveStatus statusFor(FleetDeviceRef ref) {
    return switch (ref.kind) {
      FleetDeviceKind.printer =>
        FleetLiveStatusX.fromPrinter(_printers.statusOf(ref.id)),
      FleetDeviceKind.quikot =>
        FleetLiveStatusX.fromQuikot(_quikot.statusOf(ref.id)),
    };
  }

  /// Discover printers and QuiKOT devices (session-only).
  Future<void> discoverAll() async {
    _discovering = true;
    notifyListeners();
    try {
      await Future.wait([
        _printers.discover(),
        _quikot.discover(),
      ]);
    } finally {
      _discovering = false;
      notifyListeners();
    }
  }

  Future<void> connect(FleetDeviceRef ref) async {
    switch (ref.kind) {
      case FleetDeviceKind.printer:
        final saved = _savedPrinter(ref.id);
        if (saved != null) {
          _printers.ensureAdapterFor(saved);
        }
        await _printers.connect(ref.id);
      case FleetDeviceKind.quikot:
        final saved = _savedQuikot(ref.id);
        if (saved != null) {
          _quikot.ensureAdapterFor(saved);
        }
        await _quikot.connect(ref.id);
    }
  }

  Future<void> disconnect(FleetDeviceRef ref) async {
    switch (ref.kind) {
      case FleetDeviceKind.printer:
        await _printers.disconnect(ref.id);
      case FleetDeviceKind.quikot:
        await _quikot.disconnect(ref.id);
    }
  }

  /// Test print for printers only.
  Future<DeliveredTestPrintResult?> testPrint(FleetDeviceRef ref) async {
    if (ref.kind != FleetDeviceKind.printer) return null;
    final saved = _savedPrinter(ref.id);
    if (saved == null) {
      throw StateError('Printer ${ref.id} is not in the remembered inventory');
    }
    return _printers.testPrintAndDeliver(
      printerId: saved.id,
      displayName: saved.displayName,
      transport: saved.transport,
      jobKind: saved.role == PrinterRole.kitchen
          ? PrintJobKind.kot
          : PrintJobKind.receipt,
      charactersPerLine: saved.charactersPerLine,
      host: saved.host,
      port: saved.port,
      bluetoothAddress: saved.bluetoothAddress,
    );
  }

  /// Health check for QuiKOT only.
  Future<QuikotHealthReport?> verifyHealth(FleetDeviceRef ref) async {
    if (ref.kind != FleetDeviceKind.quikot) return null;
    final saved = _savedQuikot(ref.id);
    if (saved != null) {
      _quikot.ensureAdapterFor(saved);
    }
    return _quikot.verifyHealth(ref.id);
  }

  /// Diagnostics bag for Runtime / owner surfaces (read-only).
  Map<String, Object?> toDiagnostics() {
    final s = summary;
    return {
      'fleet': s.toDiagnostics(),
      'discovering': isDiscovering,
    };
  }

  String? _printerDetail(SavedPrinter printer) {
    final parts = <String>[];
    if (printer.host != null && printer.host!.isNotEmpty) {
      parts.add('${printer.host}:${printer.effectivePort}');
    }
    if (printer.bluetoothAddress != null &&
        printer.bluetoothAddress!.isNotEmpty) {
      parts.add(printer.bluetoothAddress!);
    }
    if (printer.categoryIds.isNotEmpty) {
      parts.add('${printer.categoryIds.length} categories');
    }
    return parts.isEmpty ? null : parts.join(' · ');
  }

  String? _quikotDetail(SavedQuikotDevice device) {
    final parts = <String>[];
    if (device.tableNumber != null) {
      parts.add('Table ${device.tableNumber}');
    }
    if (device.stationId != null && device.stationId!.isNotEmpty) {
      parts.add('Station ${device.stationId}');
    }
    final hb = _quikot.lastHeartbeatOf(device.id);
    if (hb != null) {
      parts.add('HB ${hb.receivedAt.hour.toString().padLeft(2, '0')}:'
          '${hb.receivedAt.minute.toString().padLeft(2, '0')}');
    }
    return parts.isEmpty ? null : parts.join(' · ');
  }

  SavedPrinter? _savedPrinter(String id) {
    for (final printer in printerPreferences.printers) {
      if (printer.id == id) return printer;
    }
    return null;
  }

  SavedQuikotDevice? _savedQuikot(String id) {
    for (final device in quikotPreferences.devices) {
      if (device.id == id) return device;
    }
    return null;
  }

  void _onChanged() => notifyListeners();

  @visibleForTesting
  void resetForTesting() {
    // Listeners stay; underlying services reset separately in tests.
    _discovering = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _configuration.removeListener(_onChanged);
    _printers.removeListener(_onChanged);
    _quikot.removeListener(_onChanged);
    super.dispose();
  }
}
