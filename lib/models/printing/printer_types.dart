import 'print_document.dart';

/// Intended job role for a remembered or discovered printer.
enum PrinterRole { receipt, kitchen }

extension PrinterRoleX on PrinterRole {
  String get label => switch (this) {
        PrinterRole.receipt => 'Receipt',
        PrinterRole.kitchen => 'Kitchen',
      };

  String get storageValue => name;

  static PrinterRole? tryParse(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final value in PrinterRole.values) {
      if (value.name == raw) return value;
    }
    return null;
  }
}

/// Live / last-known connection status (session cache — not persisted).
enum PrinterStatus { unknown, ready, busy, offline, error }

extension PrinterStatusX on PrinterStatus {
  String get label => switch (this) {
        PrinterStatus.unknown => 'Unknown',
        PrinterStatus.ready => 'Ready',
        PrinterStatus.busy => 'Busy',
        PrinterStatus.offline => 'Offline',
        PrinterStatus.error => 'Error',
      };
}

/// Transport label — adapters specialize by kind.
enum PrinterTransportKind { simulated, usb, bluetooth, lan }

extension PrinterTransportKindX on PrinterTransportKind {
  String get label => switch (this) {
        PrinterTransportKind.simulated => 'Simulated',
        PrinterTransportKind.usb => 'USB',
        PrinterTransportKind.bluetooth => 'Bluetooth',
        PrinterTransportKind.lan => 'LAN',
      };

  String get storageValue => name;

  static PrinterTransportKind parse(String? raw) {
    for (final value in PrinterTransportKind.values) {
      if (value.name == raw) return value;
    }
    return PrinterTransportKind.simulated;
  }
}

/// Persisted printer entry under [PrinterPreferences].
class SavedPrinter {
  const SavedPrinter({
    required this.id,
    required this.displayName,
    required this.role,
    this.transport = PrinterTransportKind.simulated,
    this.charactersPerLine = 32,
    this.host,
    this.port,
    this.bluetoothAddress,
    this.stationId,
    this.categoryIds = const [],
  });

  final String id;
  final String displayName;
  final PrinterRole role;
  final PrinterTransportKind transport;
  final int charactersPerLine;

  /// LAN TCP host (IPv4/hostname). Ignored for non-LAN transports.
  final String? host;

  /// LAN TCP port (defaults to 9100 when null and transport is LAN).
  final int? port;

  /// Classic Bluetooth MAC (`AA:BB:CC:DD:EE:FF`). Ignored for non-BT.
  final String? bluetoothAddress;

  /// Optional kitchen station label (e.g. `grill`, `bar`) — KOT routing / header.
  final String? stationId;

  /// Menu category ids this kitchen printer receives.
  ///
  /// Empty list = catch-all (unmatched lines + full ticket when sole kitchen).
  /// Ignored when [role] is [PrinterRole.receipt].
  final List<String> categoryIds;

  int get effectivePort => port ?? 9100;

  /// True when this kitchen printer accepts any unmatched category.
  bool get isKitchenCatchAll =>
      role == PrinterRole.kitchen && categoryIds.isEmpty;

  /// True when this kitchen printer filters by one or more categories.
  bool get isKitchenSpecialized =>
      role == PrinterRole.kitchen && categoryIds.isNotEmpty;

  SavedPrinter copyWith({
    String? id,
    String? displayName,
    PrinterRole? role,
    PrinterTransportKind? transport,
    int? charactersPerLine,
    String? host,
    int? port,
    String? bluetoothAddress,
    String? stationId,
    List<String>? categoryIds,
    bool clearHost = false,
    bool clearPort = false,
    bool clearBluetoothAddress = false,
    bool clearStationId = false,
  }) {
    return SavedPrinter(
      id: id ?? this.id,
      displayName: displayName ?? this.displayName,
      role: role ?? this.role,
      transport: transport ?? this.transport,
      charactersPerLine: charactersPerLine ?? this.charactersPerLine,
      host: clearHost ? null : (host ?? this.host),
      port: clearPort ? null : (port ?? this.port),
      bluetoothAddress: clearBluetoothAddress
          ? null
          : (bluetoothAddress ?? this.bluetoothAddress),
      stationId: clearStationId ? null : (stationId ?? this.stationId),
      categoryIds: categoryIds ?? this.categoryIds,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'displayName': displayName,
        'role': role.storageValue,
        'transport': transport.storageValue,
        'charactersPerLine': charactersPerLine,
        'host': host,
        'port': port,
        'bluetoothAddress': bluetoothAddress,
        'stationId': stationId,
        'categoryIds': categoryIds,
      };

  factory SavedPrinter.fromJson(Map<String, dynamic> json) {
    final rawCategories = json['categoryIds'];
    final categories = <String>[];
    if (rawCategories is List) {
      for (final entry in rawCategories) {
        final id = entry?.toString().trim() ?? '';
        if (id.isNotEmpty && !categories.contains(id)) categories.add(id);
      }
    }
    return SavedPrinter(
      id: json['id']?.toString() ?? '',
      displayName: json['displayName']?.toString() ?? 'Printer',
      role: PrinterRoleX.tryParse(json['role']?.toString()) ??
          PrinterRole.receipt,
      transport: PrinterTransportKindX.parse(json['transport']?.toString()),
      charactersPerLine: json['charactersPerLine'] as int? ?? 32,
      host: json['host']?.toString(),
      port: json['port'] as int?,
      bluetoothAddress: json['bluetoothAddress']?.toString(),
      stationId: json['stationId']?.toString(),
      categoryIds: categories,
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! SavedPrinter) return false;
    if (other.id != id ||
        other.displayName != displayName ||
        other.role != role ||
        other.transport != transport ||
        other.charactersPerLine != charactersPerLine ||
        other.host != host ||
        other.port != port ||
        other.bluetoothAddress != bluetoothAddress ||
        other.stationId != stationId) {
      return false;
    }
    if (other.categoryIds.length != categoryIds.length) return false;
    for (var i = 0; i < categoryIds.length; i++) {
      if (other.categoryIds[i] != categoryIds[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
        id,
        displayName,
        role,
        transport,
        charactersPerLine,
        host,
        port,
        bluetoothAddress,
        stationId,
        Object.hashAll(categoryIds),
      );
}

/// Session discovery result — not written to ConfigurationSnapshot.
class DiscoveredPrinter {
  const DiscoveredPrinter({
    required this.id,
    required this.displayName,
    required this.transport,
    required this.status,
    this.suggestedRole,
    this.charactersPerLine = 32,
    this.discoveredAt,
    this.host,
    this.port,
    this.bluetoothAddress,
  });

  final String id;
  final String displayName;
  final PrinterTransportKind transport;
  final PrinterStatus status;
  final PrinterRole? suggestedRole;
  final int charactersPerLine;
  final DateTime? discoveredAt;
  final String? host;
  final int? port;
  final String? bluetoothAddress;

  SavedPrinter toSaved({PrinterRole? role}) {
    return SavedPrinter(
      id: id,
      displayName: displayName,
      role: role ?? suggestedRole ?? PrinterRole.receipt,
      transport: transport,
      charactersPerLine: charactersPerLine,
      host: host,
      port: port,
      bluetoothAddress: bluetoothAddress,
    );
  }
}

/// Result of a transport-agnostic test print (encode only — delivery is separate).
class TestPrintResult {
  const TestPrintResult({
    required this.printerId,
    required this.displayName,
    required this.textPreview,
    required this.bytes,
    required this.jobKind,
  });

  final String printerId;
  final String displayName;
  final String textPreview;
  final List<int> bytes;
  final PrintJobKind jobKind;

  int get byteCount => bytes.length;
}

/// Configurable kitchen dining course for course-based KOT tickets.
///
/// Catalogued under [PrinterPreferences.kitchenCourses]. Items match via
/// [OrderItem.courseId] or [categoryIds]; used by [KitchenPrintRouter] with the
/// existing printer routing pipeline (no separate router).
class KitchenCourse {
  const KitchenCourse({
    required this.id,
    required this.label,
    this.sortOrder = 0,
    this.categoryIds = const [],
  });

  final String id;
  final String label;
  final int sortOrder;

  /// Menu category ids that map to this course when [OrderItem.courseId] is unset.
  final List<String> categoryIds;

  KitchenCourse copyWith({
    String? id,
    String? label,
    int? sortOrder,
    List<String>? categoryIds,
  }) {
    return KitchenCourse(
      id: id ?? this.id,
      label: label ?? this.label,
      sortOrder: sortOrder ?? this.sortOrder,
      categoryIds: categoryIds ?? this.categoryIds,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'sortOrder': sortOrder,
        'categoryIds': categoryIds,
      };

  factory KitchenCourse.fromJson(Map<String, dynamic> json) {
    final rawCategories = json['categoryIds'];
    final categories = <String>[];
    if (rawCategories is List) {
      for (final entry in rawCategories) {
        final id = entry?.toString().trim() ?? '';
        if (id.isNotEmpty && !categories.contains(id)) categories.add(id);
      }
    }
    final id = (json['id'] ?? '').toString().trim();
    final label = (json['label'] ?? id).toString().trim();
    return KitchenCourse(
      id: id,
      label: label.isEmpty ? id : label,
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
      categoryIds: categories,
    );
  }

  static List<KitchenCourse> parseList(Object? raw) {
    if (raw is! List) return const [];
    final out = <KitchenCourse>[];
    final seen = <String>{};
    for (final entry in raw) {
      if (entry is! Map) continue;
      final course = KitchenCourse.fromJson(Map<String, dynamic>.from(entry));
      if (course.id.isEmpty || seen.contains(course.id)) continue;
      seen.add(course.id);
      out.add(course);
    }
    out.sort((a, b) {
      final byOrder = a.sortOrder.compareTo(b.sortOrder);
      if (byOrder != 0) return byOrder;
      return a.id.compareTo(b.id);
    });
    return out;
  }

  /// Sensible starter catalog mapped to [MenuData] category ids.
  static List<KitchenCourse> defaultsCatalog() => const [
        KitchenCourse(
          id: 'appetizer',
          label: 'Appetizer',
          sortOrder: 0,
          categoryIds: ['starters'],
        ),
        KitchenCourse(
          id: 'main',
          label: 'Main',
          sortOrder: 1,
          categoryIds: ['mains'],
        ),
        KitchenCourse(
          id: 'dessert',
          label: 'Dessert',
          sortOrder: 2,
          categoryIds: ['desserts'],
        ),
        KitchenCourse(
          id: 'beverage',
          label: 'Beverage',
          sortOrder: 3,
          categoryIds: ['drinks'],
        ),
      ];

  static const otherId = 'other';

  static const KitchenCourse other = KitchenCourse(
    id: otherId,
    label: 'Other',
    sortOrder: 999,
  );

  @override
  bool operator ==(Object other) {
    if (other is! KitchenCourse) return false;
    if (other.id != id ||
        other.label != label ||
        other.sortOrder != sortOrder) {
      return false;
    }
    if (other.categoryIds.length != categoryIds.length) return false;
    for (var i = 0; i < categoryIds.length; i++) {
      if (other.categoryIds[i] != categoryIds[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode =>
      Object.hash(id, label, sortOrder, Object.hashAll(categoryIds));
}
