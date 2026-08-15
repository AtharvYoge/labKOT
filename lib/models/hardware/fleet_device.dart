import '../printing/printer_types.dart';
import 'quikot_device_types.dart';

/// Kind of edge device in the unified fleet inventory.
enum FleetDeviceKind { printer, quikot }

extension FleetDeviceKindX on FleetDeviceKind {
  String get label => switch (this) {
        FleetDeviceKind.printer => 'Printer',
        FleetDeviceKind.quikot => 'QuiKOT',
      };
}

/// Stable reference into the printer or QuiKOT registry.
class FleetDeviceRef {
  const FleetDeviceRef({required this.kind, required this.id});

  final FleetDeviceKind kind;
  final String id;

  @override
  bool operator ==(Object other) {
    if (other is! FleetDeviceRef) return false;
    return other.kind == kind && other.id == id;
  }

  @override
  int get hashCode => Object.hash(kind, id);

  @override
  String toString() => '${kind.name}:$id';
}

/// Normalized live status for fleet UI (maps printer + QuiKOT enums).
enum FleetLiveStatus { unknown, online, busy, offline, error }

extension FleetLiveStatusX on FleetLiveStatus {
  String get label => switch (this) {
        FleetLiveStatus.unknown => 'Unknown',
        FleetLiveStatus.online => 'Online',
        FleetLiveStatus.busy => 'Busy',
        FleetLiveStatus.offline => 'Offline',
        FleetLiveStatus.error => 'Error',
      };

  static FleetLiveStatus fromPrinter(PrinterStatus status) => switch (status) {
        PrinterStatus.ready => FleetLiveStatus.online,
        PrinterStatus.busy => FleetLiveStatus.busy,
        PrinterStatus.offline => FleetLiveStatus.offline,
        PrinterStatus.error => FleetLiveStatus.error,
        PrinterStatus.unknown => FleetLiveStatus.unknown,
      };

  static FleetLiveStatus fromQuikot(QuikotDeviceStatus status) =>
      switch (status) {
        QuikotDeviceStatus.online => FleetLiveStatus.online,
        QuikotDeviceStatus.busy => FleetLiveStatus.busy,
        QuikotDeviceStatus.offline => FleetLiveStatus.offline,
        QuikotDeviceStatus.error => FleetLiveStatus.error,
        QuikotDeviceStatus.unknown => FleetLiveStatus.unknown,
      };
}

/// Unified inventory row over [SavedPrinter] / [SavedQuikotDevice].
class FleetDeviceRow {
  const FleetDeviceRow({
    required this.ref,
    required this.displayName,
    required this.transportLabel,
    required this.roleLabel,
    required this.status,
    this.isDefaultReceipt = false,
    this.isDefaultKitchen = false,
    this.stationId,
    this.tableNumber,
    this.paired,
    this.detail,
  });

  final FleetDeviceRef ref;
  final String displayName;
  final String transportLabel;
  final String roleLabel;
  final FleetLiveStatus status;
  final bool isDefaultReceipt;
  final bool isDefaultKitchen;
  final String? stationId;
  final int? tableNumber;
  final bool? paired;
  final String? detail;

  bool get isPrinter => ref.kind == FleetDeviceKind.printer;
  bool get isQuikot => ref.kind == FleetDeviceKind.quikot;
}

/// Aggregated counts for the fleet overview strip.
class FleetHealthSummary {
  const FleetHealthSummary({
    required this.printerCount,
    required this.quikotCount,
    required this.online,
    required this.offline,
    required this.error,
    required this.unknown,
    required this.busy,
  });

  final int printerCount;
  final int quikotCount;
  final int online;
  final int offline;
  final int error;
  final int unknown;
  final int busy;

  int get total => printerCount + quikotCount;

  factory FleetHealthSummary.fromRows(List<FleetDeviceRow> rows) {
    var printers = 0;
    var quikot = 0;
    var online = 0;
    var offline = 0;
    var error = 0;
    var unknown = 0;
    var busy = 0;
    for (final row in rows) {
      if (row.isPrinter) {
        printers++;
      } else {
        quikot++;
      }
      switch (row.status) {
        case FleetLiveStatus.online:
          online++;
        case FleetLiveStatus.offline:
          offline++;
        case FleetLiveStatus.error:
          error++;
        case FleetLiveStatus.unknown:
          unknown++;
        case FleetLiveStatus.busy:
          busy++;
      }
    }
    return FleetHealthSummary(
      printerCount: printers,
      quikotCount: quikot,
      online: online,
      offline: offline,
      error: error,
      unknown: unknown,
      busy: busy,
    );
  }

  Map<String, Object?> toDiagnostics() => {
        'printerCount': printerCount,
        'quikotCount': quikotCount,
        'online': online,
        'offline': offline,
        'error': error,
        'unknown': unknown,
        'busy': busy,
        'total': total,
      };
}
