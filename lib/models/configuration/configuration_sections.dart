import 'dart:convert';

import '../hardware/quikot_device_types.dart';
import '../order_item.dart';
import '../printing/printer_types.dart';

/// Theme preference stored in branding configuration.
enum AppThemeMode {
  light,
  dark,
  system,
}

/// Restaurant identity & compliance profile (Part 1).
class RestaurantConfiguration {
  const RestaurantConfiguration({
    required this.name,
    required this.address,
    required this.gstNumber,
    required this.fssaiNumber,
    required this.phone,
    required this.email,
    required this.website,
    required this.currencyCode,
    required this.timezone,
    required this.taxPercent,
    required this.invoicePrefix,
    required this.invoiceFooter,
    required this.businessHoursJson,
    this.logoBase64,
    this.upiPa,
    this.upiPn,
    this.paymentUri,
    this.paymentQrBase64,
  });

  final String name;
  final String? logoBase64;
  final String address;
  final String gstNumber;
  final String fssaiNumber;
  final String phone;
  final String email;
  final String website;
  final String currencyCode;
  final String timezone;

  /// Tax rate as percent (e.g. 5.0 for 5%).
  final double taxPercent;

  /// Fractional rate used by Counter, ledger, and receipts (e.g. 0.05).
  ///
  /// Invalid Studio values fall back to [defaults] (5%).
  double get taxRate {
    if (taxPercent.isNaN || taxPercent.isInfinite || taxPercent < 0) {
      return RestaurantConfiguration.defaults().taxPercent / 100.0;
    }
    return taxPercent / 100.0;
  }

  final String invoicePrefix;
  final String invoiceFooter;

  /// Opaque JSON map of weekday → open/close (Studio-editable later).
  final String businessHoursJson;

  /// UPI VPA (`pa=`) for generated payment URIs.
  final String? upiPa;

  /// UPI payee name (`pn=`).
  final String? upiPn;

  /// Full payment URI override (`upi://…`, `https://…`, etc.).
  final String? paymentUri;

  /// Uploaded static payment QR asset (Base64), parallel to [logoBase64].
  final String? paymentQrBase64;

  factory RestaurantConfiguration.defaults() => const RestaurantConfiguration(
        name: 'LabKOT Restaurant',
        address: '',
        gstNumber: '',
        fssaiNumber: '',
        phone: '',
        email: '',
        website: '',
        currencyCode: 'INR',
        timezone: 'Asia/Kolkata',
        taxPercent: 5.0,
        invoicePrefix: 'INV-',
        invoiceFooter: 'Thank you for dining with us.',
        businessHoursJson: '{}',
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'logoBase64': logoBase64,
        'address': address,
        'gstNumber': gstNumber,
        'fssaiNumber': fssaiNumber,
        'phone': phone,
        'email': email,
        'website': website,
        'currencyCode': currencyCode,
        'timezone': timezone,
        'taxPercent': taxPercent,
        'invoicePrefix': invoicePrefix,
        'invoiceFooter': invoiceFooter,
        'businessHoursJson': businessHoursJson,
        'upiPa': upiPa,
        'upiPn': upiPn,
        'paymentUri': paymentUri,
        'paymentQrBase64': paymentQrBase64,
      };

  factory RestaurantConfiguration.fromJson(Map<String, dynamic> json) {
    final defaults = RestaurantConfiguration.defaults();
    return RestaurantConfiguration(
      name: json['name'] as String? ?? defaults.name,
      logoBase64: json['logoBase64'] as String?,
      address: json['address'] as String? ?? defaults.address,
      gstNumber: json['gstNumber'] as String? ?? defaults.gstNumber,
      fssaiNumber: json['fssaiNumber'] as String? ?? defaults.fssaiNumber,
      phone: json['phone'] as String? ?? defaults.phone,
      email: json['email'] as String? ?? defaults.email,
      website: json['website'] as String? ?? defaults.website,
      currencyCode: json['currencyCode'] as String? ?? defaults.currencyCode,
      timezone: json['timezone'] as String? ?? defaults.timezone,
      taxPercent: (json['taxPercent'] as num?)?.toDouble() ?? defaults.taxPercent,
      invoicePrefix: json['invoicePrefix'] as String? ?? defaults.invoicePrefix,
      invoiceFooter: json['invoiceFooter'] as String? ?? defaults.invoiceFooter,
      businessHoursJson:
          json['businessHoursJson'] as String? ?? defaults.businessHoursJson,
      upiPa: json['upiPa'] as String?,
      upiPn: json['upiPn'] as String?,
      paymentUri: json['paymentUri'] as String?,
      paymentQrBase64: json['paymentQrBase64'] as String?,
    );
  }

  RestaurantConfiguration copyWith({
    String? name,
    String? logoBase64,
    bool clearLogo = false,
    String? address,
    String? gstNumber,
    String? fssaiNumber,
    String? phone,
    String? email,
    String? website,
    String? currencyCode,
    String? timezone,
    double? taxPercent,
    String? invoicePrefix,
    String? invoiceFooter,
    String? businessHoursJson,
    String? upiPa,
    String? upiPn,
    String? paymentUri,
    String? paymentQrBase64,
    bool clearUpiPa = false,
    bool clearUpiPn = false,
    bool clearPaymentUri = false,
    bool clearPaymentQr = false,
  }) {
    return RestaurantConfiguration(
      name: name ?? this.name,
      logoBase64: clearLogo ? null : (logoBase64 ?? this.logoBase64),
      address: address ?? this.address,
      gstNumber: gstNumber ?? this.gstNumber,
      fssaiNumber: fssaiNumber ?? this.fssaiNumber,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      website: website ?? this.website,
      currencyCode: currencyCode ?? this.currencyCode,
      timezone: timezone ?? this.timezone,
      taxPercent: taxPercent ?? this.taxPercent,
      invoicePrefix: invoicePrefix ?? this.invoicePrefix,
      invoiceFooter: invoiceFooter ?? this.invoiceFooter,
      businessHoursJson: businessHoursJson ?? this.businessHoursJson,
      upiPa: clearUpiPa ? null : (upiPa ?? this.upiPa),
      upiPn: clearUpiPn ? null : (upiPn ?? this.upiPn),
      paymentUri: clearPaymentUri ? null : (paymentUri ?? this.paymentUri),
      paymentQrBase64:
          clearPaymentQr ? null : (paymentQrBase64 ?? this.paymentQrBase64),
    );
  }
}

/// Visual branding (colors, theme, language).
class BrandingConfiguration {
  const BrandingConfiguration({
    required this.primaryBrandColor,
    required this.secondaryColor,
    required this.themeMode,
    required this.defaultLanguage,
    this.appName = '',
  });

  /// Hex color e.g. `#0D9488`.
  final String primaryBrandColor;
  final String secondaryColor;
  final AppThemeMode themeMode;
  final String defaultLanguage;

  /// Optional product/app label; empty falls back to restaurant name.
  final String appName;

  factory BrandingConfiguration.defaults() => const BrandingConfiguration(
        primaryBrandColor: '#0D9488',
        secondaryColor: '#134E4A',
        themeMode: AppThemeMode.system,
        defaultLanguage: 'en',
      );

  Map<String, dynamic> toJson() => {
        'primaryBrandColor': primaryBrandColor,
        'secondaryColor': secondaryColor,
        'themeMode': themeMode.name,
        'defaultLanguage': defaultLanguage,
        'appName': appName,
      };

  factory BrandingConfiguration.fromJson(Map<String, dynamic> json) {
    final defaults = BrandingConfiguration.defaults();
    return BrandingConfiguration(
      primaryBrandColor:
          json['primaryBrandColor'] as String? ?? defaults.primaryBrandColor,
      secondaryColor:
          json['secondaryColor'] as String? ?? defaults.secondaryColor,
      themeMode: AppThemeMode.values.firstWhere(
        (e) => e.name == json['themeMode'],
        orElse: () => defaults.themeMode,
      ),
      defaultLanguage:
          json['defaultLanguage'] as String? ?? defaults.defaultLanguage,
      appName: json['appName'] as String? ?? defaults.appName,
    );
  }

  BrandingConfiguration copyWith({
    String? primaryBrandColor,
    String? secondaryColor,
    AppThemeMode? themeMode,
    String? defaultLanguage,
    String? appName,
  }) {
    return BrandingConfiguration(
      primaryBrandColor: primaryBrandColor ?? this.primaryBrandColor,
      secondaryColor: secondaryColor ?? this.secondaryColor,
      themeMode: themeMode ?? this.themeMode,
      defaultLanguage: defaultLanguage ?? this.defaultLanguage,
      appName: appName ?? this.appName,
    );
  }
}

/// Feature flags — engine only; features themselves are not implemented.
class FeatureConfiguration {
  const FeatureConfiguration({required this.flags});

  final Map<String, bool> flags;

  static const knownKeys = [
    'splitBills',
    'discounts',
    'tips',
    'salesModule',
    'reportsModule',
    'qrOrdering',
    'reservations',
    'kitchenPrinter',
    'kitchenDisplay',
    'quikotHardware',
    'cloudBackup',
    'multiLocation',
    'ownerDashboard',
    'staffAuth',
    'aiInsights',
    'commercialLicensing',
    'firstRunOnboarding',
  ];

  factory FeatureConfiguration.defaults() => FeatureConfiguration(
        flags: {
          for (final key in knownKeys)
            key: key == 'salesModule' ||
                key == 'reportsModule' ||
                key == 'kitchenDisplay',
        },
      );

  bool isEnabled(String key) => flags[key] ?? false;

  FeatureConfiguration copyWith({Map<String, bool>? flags}) {
    return FeatureConfiguration(flags: flags ?? Map<String, bool>.from(this.flags));
  }

  FeatureConfiguration withFlag(String key, bool enabled) {
    final next = Map<String, bool>.from(flags);
    next[key] = enabled;
    return FeatureConfiguration(flags: next);
  }

  /// Human labels for Studio toggles.
  static const displayLabels = {
    'salesModule': 'Sales',
    'reportsModule': 'Reports',
    'splitBills': 'Split Bills',
    'discounts': 'Discounts',
    'tips': 'Tips',
    'reservations': 'Reservations',
    'qrOrdering': 'QR Ordering',
    'kitchenPrinter': 'Kitchen Printer',
    'kitchenDisplay': 'Kitchen Display',
    'quikotHardware': 'QuiKOT Hardware',
    'cloudBackup': 'Cloud Backup',
    'multiLocation': 'Multi-Location Config Sync',
    'ownerDashboard': 'Owner Dashboard',
    'staffAuth': 'Staff Auth (PIN)',
    'aiInsights': 'AI Insights (ledger)',
    'commercialLicensing': 'Commercial Licensing',
    'firstRunOnboarding': 'First-Run Onboarding',
  };

  Map<String, dynamic> toJson() => {'flags': flags};

  factory FeatureConfiguration.fromJson(Map<String, dynamic> json) {
    final defaults = FeatureConfiguration.defaults();
    final raw = json['flags'];
    if (raw is! Map) return defaults;
    final merged = Map<String, bool>.from(defaults.flags);
    raw.forEach((key, value) {
      if (value is bool) merged[key.toString()] = value;
    });
    return FeatureConfiguration(flags: merged);
  }
}

/// Configurable entity display names (Table → Cabana, etc.).
class EntityConfiguration {
  const EntityConfiguration({required this.labels});

  final Map<String, String> labels;

  static const knownKeys = [
    'table',
    'waiter',
    'kitchen',
    'counter',
    'customer',
    'order',
    'bill',
  ];

  factory EntityConfiguration.defaults() => const EntityConfiguration(
        labels: {
          'table': 'Table',
          'waiter': 'Waiter',
          'kitchen': 'Kitchen',
          'counter': 'Counter',
          'customer': 'Customer',
          'order': 'Order',
          'bill': 'Bill',
        },
      );

  String label(String key) => labels[key] ?? key;

  EntityConfiguration withLabel(String key, String value) {
    final next = Map<String, String>.from(labels);
    next[key] = value;
    return EntityConfiguration(labels: next);
  }

  Map<String, dynamic> toJson() => {'labels': labels};

  factory EntityConfiguration.fromJson(Map<String, dynamic> json) {
    final defaults = EntityConfiguration.defaults();
    final raw = json['labels'];
    if (raw is! Map) return defaults;
    final merged = Map<String, String>.from(defaults.labels);
    raw.forEach((key, value) {
      if (value is String && value.trim().isNotEmpty) {
        merged[key.toString()] = value;
      }
    });
    return EntityConfiguration(labels: merged);
  }
}

/// One node in a Studio workflow graph (Component Registry ID only).
///
/// [id] is the instance key within the graph; [componentId] is the catalog ID
/// (e.g. `workflow.notify`). No Flutter widgets / Runtime handlers here.
class WorkflowNode {
  const WorkflowNode({
    required this.id,
    required this.componentId,
    this.x = 0,
    this.y = 0,
    this.enabled = true,
    this.props = const {},
  });

  /// Unique instance id within [WorkflowConfiguration.nodes].
  final String id;

  /// Component Registry ID (e.g. `workflow.action`). Never a widget type.
  final String componentId;

  /// Abstract canvas coordinates for the Workflow Builder.
  final double x;
  final double y;
  final bool enabled;

  /// Opaque node parameters (condition expressions, messages, …).
  final Map<String, dynamic> props;

  WorkflowNode copyWith({
    String? id,
    String? componentId,
    double? x,
    double? y,
    bool? enabled,
    Map<String, dynamic>? props,
  }) {
    return WorkflowNode(
      id: id ?? this.id,
      componentId: componentId ?? this.componentId,
      x: x ?? this.x,
      y: y ?? this.y,
      enabled: enabled ?? this.enabled,
      props: props ?? this.props,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'componentId': componentId,
        'x': x,
        'y': y,
        'enabled': enabled,
        if (props.isNotEmpty) 'props': props,
      };

  factory WorkflowNode.fromJson(Map<String, dynamic> json) {
    final propsRaw = json['props'];
    final props = propsRaw is Map
        ? Map<String, dynamic>.from(propsRaw)
        : <String, dynamic>{};
    // Legacy step maps put extras at the top level.
    if (props.isEmpty) {
      for (final entry in json.entries) {
        if (entry.key == 'id' ||
            entry.key == 'componentId' ||
            entry.key == 'type' ||
            entry.key == 'x' ||
            entry.key == 'y' ||
            entry.key == 'enabled' ||
            entry.key == 'props') {
          continue;
        }
        props[entry.key] = entry.value;
      }
    }
    final rawId = (json['id'] ?? '').toString().trim();
    final rawComponent = (json['componentId'] ?? json['type'] ?? '')
        .toString()
        .trim();
    final componentId =
        WorkflowConfiguration._canonicalizeComponentId(rawComponent);
    // Preserve unrecognized legacy step types under props.kind.
    if (componentId == 'workflow.action' &&
        rawComponent.isNotEmpty &&
        rawComponent != 'action' &&
        rawComponent != 'workflow.action' &&
        !rawComponent.startsWith('workflow.')) {
      props.putIfAbsent('kind', () => rawComponent);
    }
    return WorkflowNode(
      id: rawId,
      componentId: componentId,
      x: (json['x'] as num?)?.toDouble() ?? 0,
      y: (json['y'] as num?)?.toDouble() ?? 0,
      enabled: json['enabled'] as bool? ?? true,
      props: props,
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! WorkflowNode) return false;
    if (other.id != id ||
        other.componentId != componentId ||
        other.x != x ||
        other.y != y ||
        other.enabled != enabled) {
      return false;
    }
    if (other.props.length != props.length) return false;
    for (final entry in props.entries) {
      if (other.props[entry.key] != entry.value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
        id,
        componentId,
        x,
        y,
        enabled,
        Object.hashAll(
          props.entries.map((e) => Object.hash(e.key, e.value)),
        ),
      );
}

/// Directed edge between two [WorkflowNode]s in a workflow graph.
class WorkflowEdge {
  const WorkflowEdge({
    required this.id,
    required this.fromNodeId,
    required this.toNodeId,
    this.label,
  });

  final String id;
  final String fromNodeId;
  final String toNodeId;

  /// Optional branch / condition label for Studio display.
  final String? label;

  WorkflowEdge copyWith({
    String? id,
    String? fromNodeId,
    String? toNodeId,
    String? label,
    bool clearLabel = false,
  }) {
    return WorkflowEdge(
      id: id ?? this.id,
      fromNodeId: fromNodeId ?? this.fromNodeId,
      toNodeId: toNodeId ?? this.toNodeId,
      label: clearLabel ? null : (label ?? this.label),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'fromNodeId': fromNodeId,
        'toNodeId': toNodeId,
        if (label != null && label!.trim().isNotEmpty) 'label': label!.trim(),
      };

  factory WorkflowEdge.fromJson(Map<String, dynamic> json) {
    final labelRaw = (json['label'] ?? json['name'])?.toString().trim();
    return WorkflowEdge(
      id: (json['id'] ?? '').toString().trim(),
      fromNodeId: (json['fromNodeId'] ??
              json['from'] ??
              json['source'] ??
              '')
          .toString()
          .trim(),
      toNodeId:
          (json['toNodeId'] ?? json['to'] ?? json['target'] ?? '')
              .toString()
              .trim(),
      label: (labelRaw == null || labelRaw.isEmpty) ? null : labelRaw,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is WorkflowEdge &&
        other.id == id &&
        other.fromNodeId == fromNodeId &&
        other.toNodeId == toNodeId &&
        other.label == label;
  }

  @override
  int get hashCode => Object.hash(id, fromNodeId, toNodeId, label);
}

/// Configurable kitchen station — catalogued under [WorkflowConfiguration]
/// metadata and assigned to printers / QuiKOT devices via [SavedPrinter.stationId].
///
/// Does not introduce a separate print router; [KitchenPrintRouter] still fans
/// out by category, while [stationId] labels the KOT ticket.
class KitchenStation {
  const KitchenStation({
    required this.id,
    required this.label,
  });

  /// Stable id used for printer / device assignment (e.g. `grill`).
  final String id;

  /// Human-readable label shown in Studio and on KOT headers when resolved.
  final String label;

  KitchenStation copyWith({String? id, String? label}) {
    return KitchenStation(
      id: id ?? this.id,
      label: label ?? this.label,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
      };

  factory KitchenStation.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] ?? '').toString().trim();
    final label = (json['label'] ?? id).toString().trim();
    return KitchenStation(
      id: id,
      label: label.isEmpty ? id : label,
    );
  }

  /// Parses [WorkflowConfiguration.metadata] `kitchenStations` entries.
  static List<KitchenStation> parseList(Object? raw) {
    if (raw is! List) return const [];
    final out = <KitchenStation>[];
    final seen = <String>{};
    for (final entry in raw) {
      if (entry is! Map) continue;
      final station = KitchenStation.fromJson(Map<String, dynamic>.from(entry));
      if (station.id.isEmpty || seen.contains(station.id)) continue;
      seen.add(station.id);
      out.add(station);
    }
    return out;
  }

  @override
  bool operator ==(Object other) {
    if (other is! KitchenStation) return false;
    return other.id == id && other.label == label;
  }

  @override
  int get hashCode => Object.hash(id, label);
}

/// Workflow graph section of the restaurant configuration tree.
///
/// Owned by [ConfigurationSnapshot] under [ConfigurationSectionKey.workflow].
/// [nodes] + [edges] are the single source of truth (Component Registry IDs).
/// Legacy opaque [definitionJson] / `steps` payloads are migrated on load.
class WorkflowConfiguration {
  const WorkflowConfiguration({
    required this.nodes,
    required this.edges,
    this.version = 1,
    this.metadata = const {},
  });

  /// Metadata key for the kitchen station catalog (list of [KitchenStation]).
  static const kitchenStationsMetadataKey = 'kitchenStations';

  /// Schema / graph format version for this workflow section.
  final int version;

  /// Graph nodes referencing Component Registry IDs only.
  final List<WorkflowNode> nodes;

  /// Directed connections between [nodes].
  final List<WorkflowEdge> edges;

  /// Studio / builder metadata — includes [kitchenStationsMetadataKey].
  final Map<String, dynamic> metadata;

  /// Empty graph — Studio Workflow Builder starts here.
  factory WorkflowConfiguration.defaults() => const WorkflowConfiguration(
        version: 1,
        nodes: [],
        edges: [],
        metadata: {},
      );

  /// Kitchen stations configured for this restaurant (workflow metadata).
  List<KitchenStation> get kitchenStations =>
      KitchenStation.parseList(metadata[kitchenStationsMetadataKey]);

  KitchenStation? kitchenStationById(String? id) {
    final key = id?.trim();
    if (key == null || key.isEmpty) return null;
    for (final station in kitchenStations) {
      if (station.id == key) return station;
    }
    return null;
  }

  /// Label for tickets / UI — catalog label when known, else the raw id.
  String? stationDisplayLabel(String? stationId) {
    final key = stationId?.trim();
    if (key == null || key.isEmpty) return null;
    return kitchenStationById(key)?.label ?? key;
  }

  WorkflowConfiguration withKitchenStations(List<KitchenStation> stations) {
    final normalized = KitchenStation.parseList(
      stations.map((s) => s.toJson()).toList(),
    );
    final next = Map<String, dynamic>.from(metadata);
    if (normalized.isEmpty) {
      next.remove(kitchenStationsMetadataKey);
    } else {
      next[kitchenStationsMetadataKey] =
          normalized.map((s) => s.toJson()).toList();
    }
    return copyWith(metadata: next);
  }

  WorkflowConfiguration upsertKitchenStation(KitchenStation station) {
    final trimmedId = station.id.trim();
    if (trimmedId.isEmpty) return this;
    final next = [
      for (final existing in kitchenStations)
        if (existing.id != trimmedId) existing,
      KitchenStation(
        id: trimmedId,
        label: station.label.trim().isEmpty ? trimmedId : station.label.trim(),
      ),
    ];
    return withKitchenStations(next);
  }

  WorkflowConfiguration removeKitchenStation(String id) {
    final key = id.trim();
    if (key.isEmpty) return this;
    return withKitchenStations([
      for (final station in kitchenStations)
        if (station.id != key) station,
    ]);
  }

  WorkflowConfiguration copyWith({
    int? version,
    List<WorkflowNode>? nodes,
    List<WorkflowEdge>? edges,
    Map<String, dynamic>? metadata,
  }) {
    return WorkflowConfiguration(
      version: version ?? this.version,
      nodes: nodes ?? this.nodes,
      edges: edges ?? this.edges,
      metadata: metadata ?? this.metadata,
    );
  }

  Map<String, dynamic> toJson() => {
        'version': version,
        'nodes': nodes.map((e) => e.toJson()).toList(),
        'edges': edges.map((e) => e.toJson()).toList(),
        'metadata': metadata,
      };

  /// Accepts typed `nodes`/`edges`, legacy `definitionJson`, or top-level `steps`.
  factory WorkflowConfiguration.fromJson(Map<String, dynamic> json) {
    if (json.isEmpty) return WorkflowConfiguration.defaults();

    final nodesRaw = json['nodes'];
    if (nodesRaw is List) {
      final nodes = nodesRaw
          .whereType<Map>()
          .map((e) => WorkflowNode.fromJson(Map<String, dynamic>.from(e)))
          .where((n) => n.id.isNotEmpty && n.componentId.isNotEmpty)
          .toList();
      final edgesRaw = json['edges'];
      final edges = edgesRaw is List
          ? edgesRaw
              .whereType<Map>()
              .map((e) => WorkflowEdge.fromJson(Map<String, dynamic>.from(e)))
              .where(
                (e) =>
                    e.id.isNotEmpty &&
                    e.fromNodeId.isNotEmpty &&
                    e.toNodeId.isNotEmpty,
              )
              .toList()
          : const <WorkflowEdge>[];
      final metadataRaw = json['metadata'];
      // Empty typed payload (or wiped graph) is a valid empty workflow.
      return WorkflowConfiguration(
        version: (json['version'] as num?)?.toInt() ?? 1,
        nodes: nodes,
        edges: edges,
        metadata: metadataRaw is Map
            ? Map<String, dynamic>.from(metadataRaw)
            : const {},
      );
    }

    final definitionRaw = json['definitionJson'];
    if (definitionRaw is String && definitionRaw.trim().isNotEmpty) {
      return WorkflowConfiguration._fromLegacyDefinition(
        definitionRaw,
        version: (json['version'] as num?)?.toInt() ?? 1,
        metadata: json['metadata'] is Map
            ? Map<String, dynamic>.from(json['metadata'] as Map)
            : const {},
      );
    }

    final stepsRaw = json['steps'];
    if (stepsRaw is List) {
      return WorkflowConfiguration._fromLegacySteps(
        stepsRaw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
        version: (json['version'] as num?)?.toInt() ?? 1,
        metadata: json['metadata'] is Map
            ? Map<String, dynamic>.from(json['metadata'] as Map)
            : const {},
      );
    }

    return WorkflowConfiguration.defaults();
  }

  /// Migrates pre-6C.1 opaque `definitionJson` (`{"steps":[…]}`).
  factory WorkflowConfiguration._fromLegacyDefinition(
    String raw, {
    int version = 1,
    Map<String, dynamic> metadata = const {},
  }) {
    try {
      final decoded = jsonDecode(raw);
      final map = decoded is Map<String, dynamic>
          ? decoded
          : decoded is Map
              ? Map<String, dynamic>.from(decoded)
              : const <String, dynamic>{};
      final steps = map['steps'];
      if (steps is! List) {
        return WorkflowConfiguration(
          version: version,
          nodes: const [],
          edges: const [],
          metadata: metadata,
        );
      }
      return WorkflowConfiguration._fromLegacySteps(
        steps.whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
        version: version,
        metadata: metadata,
      );
    } catch (_) {
      return WorkflowConfiguration(
        version: version,
        nodes: const [],
        edges: const [],
        metadata: metadata,
      );
    }
  }

  /// Linear steps → nodes + sequential edges (Component Registry IDs).
  factory WorkflowConfiguration._fromLegacySteps(
    Iterable<Map<String, dynamic>> steps, {
    int version = 1,
    Map<String, dynamic> metadata = const {},
  }) {
    final nodes = <WorkflowNode>[];
    final edges = <WorkflowEdge>[];
    String? previousId;
    var index = 0;
    for (final raw in steps) {
      final node = WorkflowNode.fromJson({
        ...raw,
        if ((raw['id'] ?? '').toString().trim().isEmpty) 'id': 'step_$index',
        'y': (raw['y'] as num?)?.toDouble() ?? index * 120.0,
      });
      if (node.id.isEmpty || node.componentId.isEmpty) {
        index++;
        continue;
      }
      nodes.add(node);
      if (previousId != null) {
        edges.add(
          WorkflowEdge(
            id: 'e_${previousId}_${node.id}',
            fromNodeId: previousId,
            toNodeId: node.id,
          ),
        );
      }
      previousId = node.id;
      index++;
    }
    return WorkflowConfiguration(
      version: version,
      nodes: nodes,
      edges: edges,
      metadata: metadata,
    );
  }

  /// Maps legacy step `type` / short names → Component Registry IDs.
  ///
  /// Known shorts match [ComponentIdResolver] aliases. Unknown types become
  /// `workflow.action` so migrated graphs stay registry-resolvable; the
  /// original type is preserved under `props.kind` in [WorkflowNode.fromJson].
  static String _canonicalizeComponentId(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return trimmed;
    if (trimmed.startsWith('workflow.')) return trimmed;
    switch (trimmed) {
      case 'start':
      case 'trigger':
        return 'workflow.start';
      case 'end':
      case 'finish':
        return 'workflow.end';
      case 'action':
        return 'workflow.action';
      case 'condition':
      case 'branch':
        return 'workflow.condition';
      case 'notify':
      case 'notification':
        return 'workflow.notify';
      case 'delay':
      case 'wait':
        return 'workflow.delay';
      default:
        return 'workflow.action';
    }
  }

  @override
  bool operator ==(Object other) {
    if (other is! WorkflowConfiguration) return false;
    if (other.version != version) return false;
    if (other.nodes.length != nodes.length) return false;
    if (other.edges.length != edges.length) return false;
    for (var i = 0; i < nodes.length; i++) {
      if (other.nodes[i] != nodes[i]) return false;
    }
    for (var i = 0; i < edges.length; i++) {
      if (other.edges[i] != edges[i]) return false;
    }
    if (other.metadata.length != metadata.length) return false;
    for (final entry in metadata.entries) {
      if (other.metadata[entry.key] != entry.value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
        version,
        Object.hashAll(nodes),
        Object.hashAll(edges),
        Object.hashAll(
          metadata.entries.map((e) => Object.hash(e.key, e.value)),
        ),
      );
}

/// One dashboard component placement in a grid layout (Component Registry ID only).
///
/// Coordinates use abstract grid units (not Flutter logical pixels).
/// [DashboardRuntime] interprets [x]/[y]/[width] for row/flex layout;
/// [height] is used by the Studio canvas (and reserved for future row span).
class DashboardComponentLayout {
  const DashboardComponentLayout({
    required this.componentId,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.visible = true,
    this.titleOverride,
  });

  /// Component Registry ID (e.g. `dashboard.revenue`). Never a widget type.
  final String componentId;
  final int x;
  final int y;
  final int width;
  final int height;
  final bool visible;

  /// Optional Studio display title; empty / null keeps the registry label.
  final String? titleOverride;

  DashboardComponentLayout copyWith({
    String? componentId,
    int? x,
    int? y,
    int? width,
    int? height,
    bool? visible,
    String? titleOverride,
    bool clearTitleOverride = false,
  }) {
    return DashboardComponentLayout(
      componentId: componentId ?? this.componentId,
      x: x ?? this.x,
      y: y ?? this.y,
      width: width ?? this.width,
      height: height ?? this.height,
      visible: visible ?? this.visible,
      titleOverride:
          clearTitleOverride ? null : (titleOverride ?? this.titleOverride),
    );
  }

  Map<String, dynamic> toJson() => {
        'componentId': componentId,
        'x': x,
        'y': y,
        'width': width,
        'height': height,
        'visible': visible,
        if (titleOverride != null && titleOverride!.trim().isNotEmpty)
          'titleOverride': titleOverride!.trim(),
      };

  factory DashboardComponentLayout.fromJson(Map<String, dynamic> json) {
    final id = (json['componentId'] ?? json['id'] ?? '').toString().trim();
    final titleRaw = json['titleOverride']?.toString().trim();
    return DashboardComponentLayout(
      componentId: id,
      x: (json['x'] as num?)?.toInt() ?? 0,
      y: (json['y'] as num?)?.toInt() ?? 0,
      width: (json['width'] as num?)?.toInt() ?? 1,
      height: (json['height'] as num?)?.toInt() ?? 1,
      visible: json['visible'] as bool? ?? true,
      titleOverride:
          (titleRaw == null || titleRaw.isEmpty) ? null : titleRaw,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DashboardComponentLayout &&
        other.componentId == componentId &&
        other.x == x &&
        other.y == y &&
        other.width == width &&
        other.height == height &&
        other.visible == visible &&
        other.titleOverride == titleOverride;
  }

  @override
  int get hashCode =>
      Object.hash(componentId, x, y, width, height, visible, titleOverride);
}

/// Dashboard layout section of the restaurant configuration tree.
///
/// Owned by [ConfigurationSnapshot] under [ConfigurationSectionKey.dashboard].
/// [layout] is the single source of truth for dashboard composition.
class DashboardConfiguration {
  const DashboardConfiguration({
    required this.layout,
    this.version = 1,
    this.metadata = const {},
  });

  /// Schema / layout format version for this dashboard section.
  final int version;

  /// Ordered collection of component placements (Component Registry IDs).
  final List<DashboardComponentLayout> layout;

  /// Reserved for future Studio / builder metadata.
  final Map<String, dynamic> metadata;

  /// Default grid matching the current production operations dashboard.
  ///
  /// 12-column abstract grid:
  /// - KPI row full width
  /// - Floor (~7) + Kitchen (~5) on the next row
  /// - Pending bills on the right half below
  factory DashboardConfiguration.defaults() => const DashboardConfiguration(
        version: 1,
        layout: [
          DashboardComponentLayout(
            componentId: 'dashboard.revenue',
            x: 0,
            y: 0,
            width: 12,
            height: 2,
            visible: true,
          ),
          DashboardComponentLayout(
            componentId: 'dashboard.floor',
            x: 0,
            y: 2,
            width: 7,
            height: 4,
            visible: true,
          ),
          DashboardComponentLayout(
            componentId: 'dashboard.kitchen',
            x: 7,
            y: 2,
            width: 5,
            height: 4,
            visible: true,
          ),
          DashboardComponentLayout(
            componentId: 'dashboard.pendingBills',
            x: 6,
            y: 6,
            width: 6,
            height: 4,
            visible: true,
          ),
        ],
        metadata: {},
      );

  /// Default layout for the remote owner dashboard (ledger analytics only).
  ///
  /// Kept separate from [defaults] so restaurant ops composition is unchanged.
  factory DashboardConfiguration.ownerDefaults() => const DashboardConfiguration(
        version: 1,
        layout: [
          DashboardComponentLayout(
            componentId: 'dashboard.sales',
            x: 0,
            y: 0,
            width: 12,
            height: 2,
            visible: true,
          ),
          DashboardComponentLayout(
            componentId: 'dashboard.avgBill',
            x: 0,
            y: 2,
            width: 6,
            height: 3,
            visible: true,
          ),
          DashboardComponentLayout(
            componentId: 'dashboard.transactions',
            x: 6,
            y: 2,
            width: 6,
            height: 3,
            visible: true,
          ),
          DashboardComponentLayout(
            componentId: 'dashboard.paymentMethods',
            x: 0,
            y: 5,
            width: 12,
            height: 4,
            visible: true,
          ),
          DashboardComponentLayout(
            componentId: 'dashboard.insights',
            x: 0,
            y: 9,
            width: 12,
            height: 6,
            visible: true,
          ),
        ],
        metadata: {'surface': 'owner'},
      );

  /// Owner composition: optional `metadata.ownerLayout`, else [ownerDefaults].
  ///
  /// Does not mutate restaurant [layout].
  DashboardConfiguration get ownerSurface {
    final raw = metadata['ownerLayout'];
    if (raw is List && raw.isNotEmpty) {
      final layout = raw
          .whereType<Map>()
          .map(
            (e) => DashboardComponentLayout.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .where((c) => c.componentId.isNotEmpty)
          .map(
            (c) => c.copyWith(
              componentId: _canonicalizeDashboardId(c.componentId),
            ),
          )
          .toList();
      if (layout.isNotEmpty) {
        return DashboardConfiguration(
          version: version,
          layout: layout,
          metadata: metadata,
        );
      }
    }
    return DashboardConfiguration.ownerDefaults();
  }

  DashboardConfiguration copyWith({
    int? version,
    List<DashboardComponentLayout>? layout,
    Map<String, dynamic>? metadata,
  }) {
    return DashboardConfiguration(
      version: version ?? this.version,
      layout: layout ?? this.layout,
      metadata: metadata ?? this.metadata,
    );
  }

  Map<String, dynamic> toJson() => {
        'version': version,
        'layout': layout.map((e) => e.toJson()).toList(),
        'metadata': metadata,
      };

  /// Accepts the typed `layout` format or legacy `widgets` maps.
  factory DashboardConfiguration.fromJson(Map<String, dynamic> json) {
    if (json.isEmpty) return DashboardConfiguration.defaults();

    final layoutRaw = json['layout'];
    if (layoutRaw is List) {
      final layout = layoutRaw
          .whereType<Map>()
          .map((e) => DashboardComponentLayout.fromJson(
                Map<String, dynamic>.from(e),
              ))
          .where((c) => c.componentId.isNotEmpty)
          .map(
            (c) => c.copyWith(
              componentId: _canonicalizeDashboardId(c.componentId),
            ),
          )
          .toList();
      if (layout.isEmpty) return DashboardConfiguration.defaults();
      final metadataRaw = json['metadata'];
      return DashboardConfiguration(
        version: (json['version'] as num?)?.toInt() ?? 1,
        layout: layout,
        metadata: metadataRaw is Map
            ? Map<String, dynamic>.from(metadataRaw)
            : const {},
      );
    }

    final widgetsRaw = json['widgets'];
    if (widgetsRaw is List) {
      return DashboardConfiguration._fromLegacyWidgets(
        widgetsRaw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
        version: (json['version'] as num?)?.toInt() ?? 1,
        metadata: json['metadata'] is Map
            ? Map<String, dynamic>.from(json['metadata'] as Map)
            : const {},
      );
    }

    return DashboardConfiguration.defaults();
  }

  /// Migrates pre-6B.1.1 `{id, visible, order, size, ...}` widget maps.
  factory DashboardConfiguration._fromLegacyWidgets(
    Iterable<Map<String, dynamic>> widgets, {
    int version = 1,
    Map<String, dynamic> metadata = const {},
  }) {
    final layout = <DashboardComponentLayout>[];
    for (final raw in widgets) {
      final id = _canonicalizeDashboardId(
        (raw['id'] ?? raw['componentId'] ?? '').toString(),
      );
      if (id.isEmpty) continue;
      final order = (raw['order'] as num?)?.toInt() ?? layout.length;
      final visible = raw['visible'] as bool? ?? true;
      final size = raw['size']?.toString();
      layout.add(
        DashboardComponentLayout(
          componentId: id,
          x: 0,
          y: order,
          width: _legacySizeToWidth(size),
          height: 2,
          visible: visible,
        ),
      );
    }
    if (layout.isEmpty) return DashboardConfiguration.defaults();
    return DashboardConfiguration(
      version: version,
      layout: layout,
      metadata: metadata,
    );
  }

  static String _canonicalizeDashboardId(String raw) {
    switch (raw.trim()) {
      case 'kpi_row':
        return 'dashboard.revenue';
      case 'floor_status':
        return 'dashboard.floor';
      case 'kitchen_ops':
        return 'dashboard.kitchen';
      case 'pending_bills':
        return 'dashboard.pendingBills';
      default:
        return raw.trim();
    }
  }

  static int _legacySizeToWidth(String? size) {
    switch (size) {
      case 'full':
        return 12;
      case 'large':
        return 7;
      case 'medium':
        return 5;
      case 'small':
        return 3;
      default:
        return 6;
    }
  }

  @override
  bool operator ==(Object other) {
    if (other is! DashboardConfiguration) return false;
    if (other.version != version) return false;
    if (other.layout.length != layout.length) return false;
    for (var i = 0; i < layout.length; i++) {
      if (other.layout[i] != layout[i]) return false;
    }
    if (other.metadata.length != metadata.length) return false;
    for (final entry in metadata.entries) {
      if (other.metadata[entry.key] != entry.value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
        version,
        Object.hashAll(layout),
        Object.hashAll(
          metadata.entries.map((e) => Object.hash(e.key, e.value)),
        ),
      );
}

/// How the receipt Payment Block sources its QR payload.
enum PaymentQrMode {
  /// Build / use a payment URI (UPI or [RestaurantConfiguration.paymentUri]).
  uri,

  /// Use uploaded [RestaurantConfiguration.paymentQrBase64] asset.
  asset,
}

extension PaymentQrModeX on PaymentQrMode {
  String get storageValue => name;

  String get label => switch (this) {
        PaymentQrMode.uri => 'Generated URI',
        PaymentQrMode.asset => 'Uploaded QR',
      };

  static PaymentQrMode parse(String? raw) {
    for (final value in PaymentQrMode.values) {
      if (value.name == raw) return value;
    }
    return PaymentQrMode.uri;
  }
}

/// Receipt-level Payment Block behavior (layout — not restaurant identity).
class PaymentQrConfig {
  const PaymentQrConfig({
    this.mode = PaymentQrMode.uri,
    this.includeAmount = true,
    this.currencyCode = 'INR',
    this.note,
  });

  final PaymentQrMode mode;

  /// When true, append `am=` from the bill total for URI mode.
  final bool includeAmount;

  /// ISO currency for UPI `cu=` (defaults to INR).
  final String currencyCode;

  /// Optional static note (`tn=`); runtime may also pass order id.
  final String? note;

  factory PaymentQrConfig.defaults() => const PaymentQrConfig();

  PaymentQrConfig copyWith({
    PaymentQrMode? mode,
    bool? includeAmount,
    String? currencyCode,
    String? note,
    bool clearNote = false,
  }) {
    return PaymentQrConfig(
      mode: mode ?? this.mode,
      includeAmount: includeAmount ?? this.includeAmount,
      currencyCode: currencyCode ?? this.currencyCode,
      note: clearNote ? null : (note ?? this.note),
    );
  }

  Map<String, dynamic> toJson() => {
        'mode': mode.storageValue,
        'includeAmount': includeAmount,
        'currencyCode': currencyCode,
        'note': note,
      };

  factory PaymentQrConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null || json.isEmpty) return PaymentQrConfig.defaults();
    return PaymentQrConfig(
      mode: PaymentQrModeX.parse(json['mode']?.toString()),
      includeAmount: json['includeAmount'] as bool? ?? true,
      currencyCode: json['currencyCode'] as String? ?? 'INR',
      note: json['note'] as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! PaymentQrConfig) return false;
    return other.mode == mode &&
        other.includeAmount == includeAmount &&
        other.currencyCode == currencyCode &&
        other.note == note;
  }

  @override
  int get hashCode => Object.hash(mode, includeAmount, currencyCode, note);
}

/// Which physical bill copy a [ReceiptCopyProfile] describes.
enum ReceiptCopyKind { customer, merchant, kitchen }

extension ReceiptCopyKindX on ReceiptCopyKind {
  String get label => switch (this) {
        ReceiptCopyKind.customer => 'Customer',
        ReceiptCopyKind.merchant => 'Merchant',
        ReceiptCopyKind.kitchen => 'Kitchen',
      };

  String get storageValue => name;

  static ReceiptCopyKind parse(String? raw) {
    for (final value in ReceiptCopyKind.values) {
      if (value.name == raw) return value;
    }
    return ReceiptCopyKind.customer;
  }
}

/// Overlay on [ReceiptConfiguration] for one physical receipt copy.
///
/// Does not introduce a second layout engine — [ReceiptConfiguration.applyCopyProfile]
/// narrows show* flags and content options, then the same [ReceiptRuntime.buildText]
/// path renders the slip.
class ReceiptCopyProfile {
  const ReceiptCopyProfile({
    required this.kind,
    this.enabled = true,
    this.copies = 1,
    this.targetPrinterRole = PrinterRole.receipt,
    this.printerId,
    this.headerLabel,
    this.includeLogo = true,
    this.includeAddress = true,
    this.includeGst = true,
    this.includePaymentQr = true,
    this.includeFooter = true,
    this.includePrices = true,
    this.includePaymentMethod = true,
    this.includeItems = true,
  }) : assert(copies > 0, 'copies must be at least 1');

  final ReceiptCopyKind kind;
  final bool enabled;
  final int copies;

  /// Prefer receipt printer for customer/merchant; kitchen for kitchen copy.
  final PrinterRole targetPrinterRole;

  /// Optional explicit printer override (otherwise role default).
  final String? printerId;

  /// Centered header under brand (e.g. CUSTOMER COPY). Null keeps bill label.
  final String? headerLabel;

  final bool includeLogo;
  final bool includeAddress;
  final bool includeGst;
  final bool includePaymentQr;
  final bool includeFooter;
  final bool includePrices;
  final bool includePaymentMethod;
  final bool includeItems;

  factory ReceiptCopyProfile.customer() => const ReceiptCopyProfile(
        kind: ReceiptCopyKind.customer,
        enabled: true,
        headerLabel: 'CUSTOMER COPY',
      );

  factory ReceiptCopyProfile.merchant() => const ReceiptCopyProfile(
        kind: ReceiptCopyKind.merchant,
        enabled: false,
        headerLabel: 'MERCHANT COPY',
        includeLogo: false,
        includePaymentQr: false,
      );

  /// Kitchen **bill** copy (not a KOT) — same Receipt Runtime, no prices/QR.
  factory ReceiptCopyProfile.kitchen() => const ReceiptCopyProfile(
        kind: ReceiptCopyKind.kitchen,
        enabled: false,
        targetPrinterRole: PrinterRole.kitchen,
        headerLabel: 'KITCHEN COPY',
        includeLogo: false,
        includeAddress: false,
        includeGst: false,
        includePaymentQr: false,
        includeFooter: false,
        includePrices: false,
        includePaymentMethod: false,
      );

  /// Default catalog: customer on; merchant/kitchen off.
  static List<ReceiptCopyProfile> defaultsCatalog() => [
        ReceiptCopyProfile.customer(),
        ReceiptCopyProfile.merchant(),
        ReceiptCopyProfile.kitchen(),
      ];

  ReceiptCopyProfile copyWith({
    ReceiptCopyKind? kind,
    bool? enabled,
    int? copies,
    PrinterRole? targetPrinterRole,
    String? printerId,
    String? headerLabel,
    bool? includeLogo,
    bool? includeAddress,
    bool? includeGst,
    bool? includePaymentQr,
    bool? includeFooter,
    bool? includePrices,
    bool? includePaymentMethod,
    bool? includeItems,
    bool clearPrinterId = false,
    bool clearHeaderLabel = false,
  }) {
    return ReceiptCopyProfile(
      kind: kind ?? this.kind,
      enabled: enabled ?? this.enabled,
      copies: copies ?? this.copies,
      targetPrinterRole: targetPrinterRole ?? this.targetPrinterRole,
      printerId: clearPrinterId ? null : (printerId ?? this.printerId),
      headerLabel:
          clearHeaderLabel ? null : (headerLabel ?? this.headerLabel),
      includeLogo: includeLogo ?? this.includeLogo,
      includeAddress: includeAddress ?? this.includeAddress,
      includeGst: includeGst ?? this.includeGst,
      includePaymentQr: includePaymentQr ?? this.includePaymentQr,
      includeFooter: includeFooter ?? this.includeFooter,
      includePrices: includePrices ?? this.includePrices,
      includePaymentMethod: includePaymentMethod ?? this.includePaymentMethod,
      includeItems: includeItems ?? this.includeItems,
    );
  }

  Map<String, dynamic> toJson() => {
        'kind': kind.storageValue,
        'enabled': enabled,
        'copies': copies,
        'targetPrinterRole': targetPrinterRole.storageValue,
        'printerId': printerId,
        'headerLabel': headerLabel,
        'includeLogo': includeLogo,
        'includeAddress': includeAddress,
        'includeGst': includeGst,
        'includePaymentQr': includePaymentQr,
        'includeFooter': includeFooter,
        'includePrices': includePrices,
        'includePaymentMethod': includePaymentMethod,
        'includeItems': includeItems,
      };

  factory ReceiptCopyProfile.fromJson(Map<String, dynamic> json) {
    final kind = ReceiptCopyKindX.parse(json['kind']?.toString());
    final fallback = switch (kind) {
      ReceiptCopyKind.customer => ReceiptCopyProfile.customer(),
      ReceiptCopyKind.merchant => ReceiptCopyProfile.merchant(),
      ReceiptCopyKind.kitchen => ReceiptCopyProfile.kitchen(),
    };
    return ReceiptCopyProfile(
      kind: kind,
      enabled: json['enabled'] as bool? ?? fallback.enabled,
      copies: (json['copies'] as num?)?.toInt() ?? fallback.copies,
      targetPrinterRole: PrinterRoleX.tryParse(
            json['targetPrinterRole']?.toString(),
          ) ??
          fallback.targetPrinterRole,
      printerId: json['printerId'] as String? ?? fallback.printerId,
      headerLabel: json['headerLabel'] as String? ?? fallback.headerLabel,
      includeLogo: json['includeLogo'] as bool? ?? fallback.includeLogo,
      includeAddress:
          json['includeAddress'] as bool? ?? fallback.includeAddress,
      includeGst: json['includeGst'] as bool? ?? fallback.includeGst,
      includePaymentQr:
          json['includePaymentQr'] as bool? ?? fallback.includePaymentQr,
      includeFooter: json['includeFooter'] as bool? ?? fallback.includeFooter,
      includePrices: json['includePrices'] as bool? ?? fallback.includePrices,
      includePaymentMethod: json['includePaymentMethod'] as bool? ??
          fallback.includePaymentMethod,
      includeItems: json['includeItems'] as bool? ?? fallback.includeItems,
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! ReceiptCopyProfile) return false;
    return other.kind == kind &&
        other.enabled == enabled &&
        other.copies == copies &&
        other.targetPrinterRole == targetPrinterRole &&
        other.printerId == printerId &&
        other.headerLabel == headerLabel &&
        other.includeLogo == includeLogo &&
        other.includeAddress == includeAddress &&
        other.includeGst == includeGst &&
        other.includePaymentQr == includePaymentQr &&
        other.includeFooter == includeFooter &&
        other.includePrices == includePrices &&
        other.includePaymentMethod == includePaymentMethod &&
        other.includeItems == includeItems;
  }

  @override
  int get hashCode => Object.hash(
        kind,
        enabled,
        copies,
        targetPrinterRole,
        printerId,
        headerLabel,
        includeLogo,
        includeAddress,
        includeGst,
        includePaymentQr,
        includeFooter,
        includePrices,
        includePaymentMethod,
        includeItems,
      );
}

/// Receipt / invoice section visibility & order for Studio receipt builder.
class ReceiptConfiguration {
  const ReceiptConfiguration({
    required this.sections,
    required this.showLogo,
    required this.showAddress,
    required this.showGst,
    required this.showQr,
    required this.showFooter,
    this.paymentQr = const PaymentQrConfig(),
    this.copyProfiles = const [],
    this.headerLabel,
    this.includePrices = true,
    this.includePaymentMethod = true,
    this.includeItems = true,
  });

  /// Ordered short section keys (`logo`, `gst`, …) — see [ComponentIdResolver].
  final List<String> sections;
  final bool showLogo;
  final bool showAddress;
  final bool showGst;

  /// Payment Block visibility (`qr` / `receipt.qr`).
  final bool showQr;
  final bool showFooter;

  /// Payment Block mode / URI options (restaurant holds VPA / asset).
  final PaymentQrConfig paymentQr;

  /// Configurable physical copies (customer / merchant / kitchen bill).
  final List<ReceiptCopyProfile> copyProfiles;

  /// Optional copy header (e.g. CUSTOMER COPY). Null → "{bill} RECEIPT".
  final String? headerLabel;

  /// When false, item/totals money lines are omitted (kitchen bill copy).
  final bool includePrices;

  /// When false, omits the Payment method line under totals.
  final bool includePaymentMethod;

  /// When false, drops the items section for this render pass.
  final bool includeItems;

  factory ReceiptConfiguration.defaults() => ReceiptConfiguration(
        sections: const [
          'header',
          'logo',
          'address',
          'items',
          'totals',
          'gst',
          'footer',
        ],
        showLogo: true,
        showAddress: true,
        showGst: true,
        showQr: false,
        showFooter: true,
        paymentQr: const PaymentQrConfig(),
        copyProfiles: ReceiptCopyProfile.defaultsCatalog(),
      );

  /// Enabled profiles in catalog order (falls back to a single customer copy).
  List<ReceiptCopyProfile> get enabledCopyProfiles {
    final enabled = [
      for (final profile in copyProfiles)
        if (profile.enabled) profile,
    ];
    if (enabled.isNotEmpty) return enabled;
    return [ReceiptCopyProfile.customer()];
  }

  ReceiptCopyProfile? profileFor(ReceiptCopyKind kind) {
    for (final profile in copyProfiles) {
      if (profile.kind == kind) return profile;
    }
    return null;
  }

  /// Narrows this layout for one [ReceiptCopyProfile] — same renderer path.
  ReceiptConfiguration applyCopyProfile(ReceiptCopyProfile profile) {
    var nextSections = sections;
    if (!profile.includeItems) {
      nextSections = [
        for (final section in sections)
          if (section != 'items' && section != 'receipt.items') section,
      ];
    }
    return copyWith(
      sections: nextSections,
      showLogo: showLogo && profile.includeLogo,
      showAddress: showAddress && profile.includeAddress,
      showGst: showGst && profile.includeGst,
      showQr: showQr && profile.includePaymentQr,
      showFooter: showFooter && profile.includeFooter,
      headerLabel: profile.headerLabel ?? headerLabel,
      includePrices: includePrices && profile.includePrices,
      includePaymentMethod:
          includePaymentMethod && profile.includePaymentMethod,
      includeItems: includeItems && profile.includeItems,
      copyProfiles: copyProfiles,
    );
  }

  ReceiptConfiguration copyWith({
    List<String>? sections,
    bool? showLogo,
    bool? showAddress,
    bool? showGst,
    bool? showQr,
    bool? showFooter,
    PaymentQrConfig? paymentQr,
    List<ReceiptCopyProfile>? copyProfiles,
    String? headerLabel,
    bool? includePrices,
    bool? includePaymentMethod,
    bool? includeItems,
    bool clearHeaderLabel = false,
  }) {
    return ReceiptConfiguration(
      sections: sections ?? this.sections,
      showLogo: showLogo ?? this.showLogo,
      showAddress: showAddress ?? this.showAddress,
      showGst: showGst ?? this.showGst,
      showQr: showQr ?? this.showQr,
      showFooter: showFooter ?? this.showFooter,
      paymentQr: paymentQr ?? this.paymentQr,
      copyProfiles: copyProfiles ?? this.copyProfiles,
      headerLabel:
          clearHeaderLabel ? null : (headerLabel ?? this.headerLabel),
      includePrices: includePrices ?? this.includePrices,
      includePaymentMethod:
          includePaymentMethod ?? this.includePaymentMethod,
      includeItems: includeItems ?? this.includeItems,
    );
  }

  Map<String, dynamic> toJson() => {
        'sections': sections,
        'showLogo': showLogo,
        'showAddress': showAddress,
        'showGst': showGst,
        'showQr': showQr,
        'showFooter': showFooter,
        'paymentQr': paymentQr.toJson(),
        'copyProfiles': [
          for (final profile in copyProfiles) profile.toJson(),
        ],
        if (headerLabel != null) 'headerLabel': headerLabel,
        'includePrices': includePrices,
        'includePaymentMethod': includePaymentMethod,
        'includeItems': includeItems,
      };

  factory ReceiptConfiguration.fromJson(Map<String, dynamic> json) {
    final defaults = ReceiptConfiguration.defaults();
    final sectionsRaw = json['sections'];
    final paymentRaw = json['paymentQr'];
    final profilesRaw = json['copyProfiles'];
    List<ReceiptCopyProfile> profiles;
    if (profilesRaw is List) {
      profiles = [
        for (final entry in profilesRaw)
          if (entry is Map<String, dynamic>)
            ReceiptCopyProfile.fromJson(entry)
          else if (entry is Map)
            ReceiptCopyProfile.fromJson(Map<String, dynamic>.from(entry)),
      ];
    } else {
      profiles = defaults.copyProfiles;
    }
    return ReceiptConfiguration(
      sections: sectionsRaw is List
          ? sectionsRaw.map((e) => e.toString()).toList()
          : defaults.sections,
      showLogo: json['showLogo'] as bool? ?? defaults.showLogo,
      showAddress: json['showAddress'] as bool? ?? defaults.showAddress,
      showGst: json['showGst'] as bool? ?? defaults.showGst,
      showQr: json['showQr'] as bool? ?? defaults.showQr,
      showFooter: json['showFooter'] as bool? ?? defaults.showFooter,
      paymentQr: paymentRaw is Map<String, dynamic>
          ? PaymentQrConfig.fromJson(paymentRaw)
          : paymentRaw is Map
              ? PaymentQrConfig.fromJson(Map<String, dynamic>.from(paymentRaw))
              : defaults.paymentQr,
      copyProfiles: profiles,
      headerLabel: json['headerLabel'] as String? ?? defaults.headerLabel,
      includePrices: json['includePrices'] as bool? ?? defaults.includePrices,
      includePaymentMethod: json['includePaymentMethod'] as bool? ??
          defaults.includePaymentMethod,
      includeItems: json['includeItems'] as bool? ?? defaults.includeItems,
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! ReceiptConfiguration) return false;
    if (other.showLogo != showLogo ||
        other.showAddress != showAddress ||
        other.showGst != showGst ||
        other.showQr != showQr ||
        other.showFooter != showFooter ||
        other.paymentQr != paymentQr ||
        other.headerLabel != headerLabel ||
        other.includePrices != includePrices ||
        other.includePaymentMethod != includePaymentMethod ||
        other.includeItems != includeItems) {
      return false;
    }
    if (other.sections.length != sections.length) return false;
    for (var i = 0; i < sections.length; i++) {
      if (other.sections[i] != sections[i]) return false;
    }
    if (other.copyProfiles.length != copyProfiles.length) return false;
    for (var i = 0; i < copyProfiles.length; i++) {
      if (other.copyProfiles[i] != copyProfiles[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
        Object.hashAll(sections),
        showLogo,
        showAddress,
        showGst,
        showQr,
        showFooter,
        paymentQr,
        Object.hashAll(copyProfiles),
        headerLabel,
        includePrices,
        includePaymentMethod,
        includeItems,
      );
}

/// Waiter app layout preferences (Studio-editable).
class WaiterConfiguration {
  const WaiterConfiguration({
    required this.gridColumns,
    required this.buttonSize,
    required this.defaultScreen,
    required this.quickBillButton,
    required this.notificationsEnabled,
    required this.menuLayout,
    this.compactMode = false,
    this.menuDensity = 'comfortable',
    this.notificationSound = true,
    this.notificationVibration = true,
  });

  final int gridColumns;
  final String buttonSize;
  final String defaultScreen;
  final bool quickBillButton;
  final bool notificationsEnabled;
  final String menuLayout;
  final bool compactMode;
  final String menuDensity;
  final bool notificationSound;
  final bool notificationVibration;

  factory WaiterConfiguration.defaults() => const WaiterConfiguration(
        gridColumns: 3,
        buttonSize: 'medium',
        defaultScreen: 'tables',
        quickBillButton: true,
        notificationsEnabled: true,
        menuLayout: 'categories',
      );

  Map<String, dynamic> toJson() => {
        'gridColumns': gridColumns,
        'buttonSize': buttonSize,
        'defaultScreen': defaultScreen,
        'quickBillButton': quickBillButton,
        'notificationsEnabled': notificationsEnabled,
        'menuLayout': menuLayout,
        'compactMode': compactMode,
        'menuDensity': menuDensity,
        'notificationSound': notificationSound,
        'notificationVibration': notificationVibration,
      };

  factory WaiterConfiguration.fromJson(Map<String, dynamic> json) {
    final defaults = WaiterConfiguration.defaults();
    return WaiterConfiguration(
      gridColumns: json['gridColumns'] as int? ?? defaults.gridColumns,
      buttonSize: json['buttonSize'] as String? ?? defaults.buttonSize,
      defaultScreen: json['defaultScreen'] as String? ?? defaults.defaultScreen,
      quickBillButton:
          json['quickBillButton'] as bool? ?? defaults.quickBillButton,
      notificationsEnabled: json['notificationsEnabled'] as bool? ??
          defaults.notificationsEnabled,
      menuLayout: json['menuLayout'] as String? ?? defaults.menuLayout,
      compactMode: json['compactMode'] as bool? ?? defaults.compactMode,
      menuDensity: json['menuDensity'] as String? ?? defaults.menuDensity,
      notificationSound:
          json['notificationSound'] as bool? ?? defaults.notificationSound,
      notificationVibration: json['notificationVibration'] as bool? ??
          defaults.notificationVibration,
    );
  }

  WaiterConfiguration copyWith({
    int? gridColumns,
    String? buttonSize,
    String? defaultScreen,
    bool? quickBillButton,
    bool? notificationsEnabled,
    String? menuLayout,
    bool? compactMode,
    String? menuDensity,
    bool? notificationSound,
    bool? notificationVibration,
  }) {
    return WaiterConfiguration(
      gridColumns: gridColumns ?? this.gridColumns,
      buttonSize: buttonSize ?? this.buttonSize,
      defaultScreen: defaultScreen ?? this.defaultScreen,
      quickBillButton: quickBillButton ?? this.quickBillButton,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      menuLayout: menuLayout ?? this.menuLayout,
      compactMode: compactMode ?? this.compactMode,
      menuDensity: menuDensity ?? this.menuDensity,
      notificationSound: notificationSound ?? this.notificationSound,
      notificationVibration:
          notificationVibration ?? this.notificationVibration,
    );
  }
}

/// Counter app shell preferences (Studio-editable).
class CounterConfiguration {
  const CounterConfiguration({
    required this.defaultPage,
    required this.sidebarStyle,
    required this.compactMode,
    required this.dashboardWidgetIds,
    required this.keyboardShortcutsJson,
    required this.billingLayout,
    this.dashboardDensity = 'comfortable',
    this.keyboardShortcutsEnabled = true,
    this.themePreference = 'system',
    this.desktopDensity = 'comfortable',
  });

  final String defaultPage;
  final String sidebarStyle;
  final bool compactMode;
  final List<String> dashboardWidgetIds;
  final String keyboardShortcutsJson;
  final String billingLayout;
  final String dashboardDensity;
  final bool keyboardShortcutsEnabled;
  final String themePreference;
  final String desktopDensity;

  factory CounterConfiguration.defaults() => const CounterConfiguration(
        defaultPage: 'dashboard',
        sidebarStyle: 'expanded',
        compactMode: false,
        dashboardWidgetIds: [
          'kpi_row',
          'floor_status',
          'kitchen_ops',
          'pending_bills',
        ],
        keyboardShortcutsJson: '{}',
        billingLayout: 'two_pane',
      );

  Map<String, dynamic> toJson() => {
        'defaultPage': defaultPage,
        'sidebarStyle': sidebarStyle,
        'compactMode': compactMode,
        'dashboardWidgetIds': dashboardWidgetIds,
        'keyboardShortcutsJson': keyboardShortcutsJson,
        'billingLayout': billingLayout,
        'dashboardDensity': dashboardDensity,
        'keyboardShortcutsEnabled': keyboardShortcutsEnabled,
        'themePreference': themePreference,
        'desktopDensity': desktopDensity,
      };

  factory CounterConfiguration.fromJson(Map<String, dynamic> json) {
    final defaults = CounterConfiguration.defaults();
    final ids = json['dashboardWidgetIds'];
    return CounterConfiguration(
      defaultPage: json['defaultPage'] as String? ?? defaults.defaultPage,
      sidebarStyle: json['sidebarStyle'] as String? ?? defaults.sidebarStyle,
      compactMode: json['compactMode'] as bool? ?? defaults.compactMode,
      dashboardWidgetIds: ids is List
          ? ids.map((e) => e.toString()).toList()
          : defaults.dashboardWidgetIds,
      keyboardShortcutsJson: json['keyboardShortcutsJson'] as String? ??
          defaults.keyboardShortcutsJson,
      billingLayout: json['billingLayout'] as String? ?? defaults.billingLayout,
      dashboardDensity:
          json['dashboardDensity'] as String? ?? defaults.dashboardDensity,
      keyboardShortcutsEnabled: json['keyboardShortcutsEnabled'] as bool? ??
          defaults.keyboardShortcutsEnabled,
      themePreference:
          json['themePreference'] as String? ?? defaults.themePreference,
      desktopDensity:
          json['desktopDensity'] as String? ?? defaults.desktopDensity,
    );
  }

  CounterConfiguration copyWith({
    String? defaultPage,
    String? sidebarStyle,
    bool? compactMode,
    List<String>? dashboardWidgetIds,
    String? keyboardShortcutsJson,
    String? billingLayout,
    String? dashboardDensity,
    bool? keyboardShortcutsEnabled,
    String? themePreference,
    String? desktopDensity,
  }) {
    return CounterConfiguration(
      defaultPage: defaultPage ?? this.defaultPage,
      sidebarStyle: sidebarStyle ?? this.sidebarStyle,
      compactMode: compactMode ?? this.compactMode,
      dashboardWidgetIds: dashboardWidgetIds ?? this.dashboardWidgetIds,
      keyboardShortcutsJson:
          keyboardShortcutsJson ?? this.keyboardShortcutsJson,
      billingLayout: billingLayout ?? this.billingLayout,
      dashboardDensity: dashboardDensity ?? this.dashboardDensity,
      keyboardShortcutsEnabled:
          keyboardShortcutsEnabled ?? this.keyboardShortcutsEnabled,
      themePreference: themePreference ?? this.themePreference,
      desktopDensity: desktopDensity ?? this.desktopDensity,
    );
  }
}

/// Persisted printer inventory + role defaults (Studio Printers section).
///
/// Discovery/status stay in-memory on [PrinterManagementService]. Transport
/// kinds are labels only — USB/Bluetooth/LAN I/O is deferred past Step 7.3.
class PrinterPreferences {
  const PrinterPreferences({
    required this.printers,
    this.defaultReceiptPrinterId,
    this.defaultKitchenPrinterId,
    this.autoDiscoverOnLaunch = false,
    this.courseTicketsEnabled = false,
    this.separateCourseTickets = true,
    this.kitchenCourses = const [],
  });

  final List<SavedPrinter> printers;
  final String? defaultReceiptPrinterId;
  final String? defaultKitchenPrinterId;

  /// Reserved preference — discovery remains manual/stub until transports land.
  final bool autoDiscoverOnLaunch;

  /// When true, KOTs use [kitchenCourses] (headers and/or separate tickets).
  final bool courseTicketsEnabled;

  /// When true with [courseTicketsEnabled], one print job per course per printer.
  /// When false, items are grouped under course headers on a single ticket.
  final bool separateCourseTickets;

  /// Ordered course catalog for kitchen tickets.
  final List<KitchenCourse> kitchenCourses;

  factory PrinterPreferences.defaults() => const PrinterPreferences(
        printers: [],
        autoDiscoverOnLaunch: false,
        courseTicketsEnabled: false,
        separateCourseTickets: true,
        kitchenCourses: [],
      );

  SavedPrinter? printerById(String id) {
    for (final printer in printers) {
      if (printer.id == id) return printer;
    }
    return null;
  }

  String? defaultIdFor(PrinterRole role) {
    return switch (role) {
      PrinterRole.receipt => defaultReceiptPrinterId,
      PrinterRole.kitchen => defaultKitchenPrinterId,
    };
  }

  SavedPrinter? defaultPrinterFor(PrinterRole role) {
    final id = defaultIdFor(role);
    if (id == null) return null;
    return printerById(id);
  }

  PrinterPreferences remember(SavedPrinter printer) {
    final next = [
      for (final existing in printers)
        if (existing.id != printer.id) existing,
      printer,
    ];
    var prefs = copyWith(printers: next);
    // First printer for a role becomes the default when unset.
    if (printer.role == PrinterRole.receipt &&
        prefs.defaultReceiptPrinterId == null) {
      prefs = prefs.copyWith(defaultReceiptPrinterId: printer.id);
    }
    if (printer.role == PrinterRole.kitchen &&
        prefs.defaultKitchenPrinterId == null) {
      prefs = prefs.copyWith(defaultKitchenPrinterId: printer.id);
    }
    return prefs;
  }

  PrinterPreferences remove(String printerId) {
    final next = [
      for (final printer in printers)
        if (printer.id != printerId) printer,
    ];
    return copyWith(
      printers: next,
      clearDefaultReceiptPrinterId: defaultReceiptPrinterId == printerId,
      clearDefaultKitchenPrinterId: defaultKitchenPrinterId == printerId,
    );
  }

  PrinterPreferences assignRole(String printerId, PrinterRole role) {
    final existing = printerById(printerId);
    if (existing == null) return this;
    final previousRole = existing.role;
    final updated = existing.copyWith(role: role);
    final next = [
      for (final printer in printers)
        if (printer.id == printerId) updated else printer,
    ];
    var prefs = copyWith(printers: next);

    if (previousRole == PrinterRole.receipt &&
        role != PrinterRole.receipt &&
        prefs.defaultReceiptPrinterId == printerId) {
      prefs = prefs.copyWith(clearDefaultReceiptPrinterId: true);
    }
    if (previousRole == PrinterRole.kitchen &&
        role != PrinterRole.kitchen &&
        prefs.defaultKitchenPrinterId == printerId) {
      prefs = prefs.copyWith(clearDefaultKitchenPrinterId: true);
    }

    if (role == PrinterRole.receipt && prefs.defaultReceiptPrinterId == null) {
      prefs = prefs.copyWith(defaultReceiptPrinterId: printerId);
    }
    if (role == PrinterRole.kitchen && prefs.defaultKitchenPrinterId == null) {
      prefs = prefs.copyWith(defaultKitchenPrinterId: printerId);
    }
    return prefs;
  }

  /// Kitchen printers only (role filter for routing / Studio).
  List<SavedPrinter> get kitchenPrinters => [
        for (final printer in printers)
          if (printer.role == PrinterRole.kitchen) printer,
      ];

  /// Updates station / category routing on a saved kitchen printer.
  PrinterPreferences updateRouting(
    String printerId, {
    String? stationId,
    List<String>? categoryIds,
    bool clearStationId = false,
  }) {
    final existing = printerById(printerId);
    if (existing == null) return this;
    final normalizedCategories = categoryIds == null
        ? null
        : [
            for (final raw in categoryIds)
              if (raw.trim().isNotEmpty) raw.trim(),
          ];
    final updated = existing.copyWith(
      stationId: stationId,
      categoryIds: normalizedCategories,
      clearStationId: clearStationId,
    );
    return copyWith(
      printers: [
        for (final printer in printers)
          if (printer.id == printerId) updated else printer,
      ],
    );
  }

  PrinterPreferences withCourseTickets({
    bool? enabled,
    bool? separateTickets,
    List<KitchenCourse>? courses,
  }) {
    return copyWith(
      courseTicketsEnabled: enabled,
      separateCourseTickets: separateTickets,
      kitchenCourses: courses,
    );
  }

  PrinterPreferences upsertKitchenCourse(KitchenCourse course) {
    final trimmedId = course.id.trim();
    if (trimmedId.isEmpty) return this;
    final next = [
      for (final existing in kitchenCourses)
        if (existing.id != trimmedId) existing,
      KitchenCourse(
        id: trimmedId,
        label: course.label.trim().isEmpty ? trimmedId : course.label.trim(),
        sortOrder: course.sortOrder,
        categoryIds: course.categoryIds,
      ),
    ];
    return copyWith(kitchenCourses: KitchenCourse.parseList(next));
  }

  PrinterPreferences removeKitchenCourse(String id) {
    final key = id.trim();
    if (key.isEmpty) return this;
    return copyWith(
      kitchenCourses: [
        for (final course in kitchenCourses)
          if (course.id != key) course,
      ],
    );
  }

  KitchenCourse? kitchenCourseById(String? id) {
    final key = id?.trim();
    if (key == null || key.isEmpty) return null;
    for (final course in kitchenCourses) {
      if (course.id == key) return course;
    }
    return null;
  }

  /// Resolves the course for an order line (explicit id → category map → other).
  KitchenCourse resolveCourseForItem(OrderItem item) {
    final explicit = item.courseId?.trim();
    if (explicit != null && explicit.isNotEmpty) {
      final match = kitchenCourseById(explicit);
      if (match != null) return match;
      return KitchenCourse(
        id: explicit,
        label: explicit,
        sortOrder: KitchenCourse.other.sortOrder,
      );
    }
    final category = item.categoryId?.trim();
    if (category != null && category.isNotEmpty) {
      for (final course in kitchenCourses) {
        if (course.categoryIds.contains(category)) return course;
      }
    }
    return KitchenCourse.other;
  }

  PrinterPreferences setDefault({
    required PrinterRole role,
    required String? printerId,
  }) {
    if (printerId != null && printerById(printerId) == null) {
      return this;
    }
    return switch (role) {
      PrinterRole.receipt => copyWith(
          defaultReceiptPrinterId: printerId,
          clearDefaultReceiptPrinterId: printerId == null,
        ),
      PrinterRole.kitchen => copyWith(
          defaultKitchenPrinterId: printerId,
          clearDefaultKitchenPrinterId: printerId == null,
        ),
    };
  }

  Map<String, dynamic> toJson() => {
        'printers': printers.map((p) => p.toJson()).toList(),
        'defaultReceiptPrinterId': defaultReceiptPrinterId,
        'defaultKitchenPrinterId': defaultKitchenPrinterId,
        'autoDiscoverOnLaunch': autoDiscoverOnLaunch,
        'courseTicketsEnabled': courseTicketsEnabled,
        'separateCourseTickets': separateCourseTickets,
        'kitchenCourses': kitchenCourses.map((c) => c.toJson()).toList(),
      };

  factory PrinterPreferences.fromJson(Map<String, dynamic> json) {
    final defaults = PrinterPreferences.defaults();
    final raw = json['printers'];
    final printers = <SavedPrinter>[];
    if (raw is List) {
      for (final entry in raw) {
        if (entry is Map<String, dynamic>) {
          final printer = SavedPrinter.fromJson(entry);
          if (printer.id.isNotEmpty) printers.add(printer);
        } else if (entry is Map) {
          final printer =
              SavedPrinter.fromJson(Map<String, dynamic>.from(entry));
          if (printer.id.isNotEmpty) printers.add(printer);
        }
      }
    }
    return PrinterPreferences(
      printers: printers,
      defaultReceiptPrinterId: json['defaultReceiptPrinterId'] as String? ??
          defaults.defaultReceiptPrinterId,
      defaultKitchenPrinterId: json['defaultKitchenPrinterId'] as String? ??
          defaults.defaultKitchenPrinterId,
      autoDiscoverOnLaunch: json['autoDiscoverOnLaunch'] as bool? ??
          defaults.autoDiscoverOnLaunch,
      courseTicketsEnabled: json['courseTicketsEnabled'] as bool? ??
          defaults.courseTicketsEnabled,
      separateCourseTickets: json['separateCourseTickets'] as bool? ??
          defaults.separateCourseTickets,
      kitchenCourses: KitchenCourse.parseList(json['kitchenCourses']),
    );
  }

  PrinterPreferences copyWith({
    List<SavedPrinter>? printers,
    String? defaultReceiptPrinterId,
    String? defaultKitchenPrinterId,
    bool? autoDiscoverOnLaunch,
    bool? courseTicketsEnabled,
    bool? separateCourseTickets,
    List<KitchenCourse>? kitchenCourses,
    bool clearDefaultReceiptPrinterId = false,
    bool clearDefaultKitchenPrinterId = false,
  }) {
    return PrinterPreferences(
      printers: printers ?? this.printers,
      defaultReceiptPrinterId: clearDefaultReceiptPrinterId
          ? null
          : (defaultReceiptPrinterId ?? this.defaultReceiptPrinterId),
      defaultKitchenPrinterId: clearDefaultKitchenPrinterId
          ? null
          : (defaultKitchenPrinterId ?? this.defaultKitchenPrinterId),
      autoDiscoverOnLaunch:
          autoDiscoverOnLaunch ?? this.autoDiscoverOnLaunch,
      courseTicketsEnabled:
          courseTicketsEnabled ?? this.courseTicketsEnabled,
      separateCourseTickets:
          separateCourseTickets ?? this.separateCourseTickets,
      kitchenCourses: kitchenCourses ?? this.kitchenCourses,
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! PrinterPreferences) return false;
    if (other.defaultReceiptPrinterId != defaultReceiptPrinterId ||
        other.defaultKitchenPrinterId != defaultKitchenPrinterId ||
        other.autoDiscoverOnLaunch != autoDiscoverOnLaunch ||
        other.courseTicketsEnabled != courseTicketsEnabled ||
        other.separateCourseTickets != separateCourseTickets) {
      return false;
    }
    if (other.printers.length != printers.length) return false;
    for (var i = 0; i < printers.length; i++) {
      if (other.printers[i] != printers[i]) return false;
    }
    if (other.kitchenCourses.length != kitchenCourses.length) return false;
    for (var i = 0; i < kitchenCourses.length; i++) {
      if (other.kitchenCourses[i] != kitchenCourses[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
        Object.hashAll(printers),
        defaultReceiptPrinterId,
        defaultKitchenPrinterId,
        autoDiscoverOnLaunch,
        courseTicketsEnabled,
        separateCourseTickets,
        Object.hashAll(kitchenCourses),
      );
}

/// Persisted QuiKOT device inventory (Studio / pairing).
///
/// Discovery, heartbeat, and live pairing state stay in-memory on
/// [QuikotDeviceManagementService]. Transports are labels only — no real I/O.
class QuikotDevicePreferences {
  const QuikotDevicePreferences({
    required this.devices,
    this.autoDiscoverOnLaunch = false,
  });

  final List<SavedQuikotDevice> devices;

  /// Reserved — discovery remains manual/stub until transports land.
  final bool autoDiscoverOnLaunch;

  factory QuikotDevicePreferences.defaults() => const QuikotDevicePreferences(
        devices: [],
        autoDiscoverOnLaunch: false,
      );

  SavedQuikotDevice? deviceById(String id) {
    for (final device in devices) {
      if (device.id == id) return device;
    }
    return null;
  }

  List<SavedQuikotDevice> devicesForRole(QuikotDeviceRole role) => [
        for (final device in devices)
          if (device.role == role) device,
      ];

  QuikotDevicePreferences remember(SavedQuikotDevice device) {
    final next = [
      for (final existing in devices)
        if (existing.id != device.id) existing,
      device,
    ];
    return copyWith(devices: next);
  }

  QuikotDevicePreferences remove(String deviceId) {
    return copyWith(
      devices: [
        for (final device in devices)
          if (device.id != deviceId) device,
      ],
    );
  }

  QuikotDevicePreferences assignRole(String deviceId, QuikotDeviceRole role) {
    final existing = deviceById(deviceId);
    if (existing == null) return this;
    final updated = existing.copyWith(role: role);
    return copyWith(
      devices: [
        for (final device in devices)
          if (device.id == deviceId) updated else device,
      ],
    );
  }

  /// Updates the persisted display name (Studio rename).
  QuikotDevicePreferences rename(String deviceId, String displayName) {
    final existing = deviceById(deviceId);
    if (existing == null) return this;
    final trimmed = displayName.trim();
    if (trimmed.isEmpty) return this;
    final updated = existing.copyWith(displayName: trimmed);
    return copyWith(
      devices: [
        for (final device in devices)
          if (device.id == deviceId) updated else device,
      ],
    );
  }

  /// Updates optional table / station bindings for a saved device.
  QuikotDevicePreferences updateBindings(
    String deviceId, {
    int? tableNumber,
    String? stationId,
    bool clearTableNumber = false,
    bool clearStationId = false,
  }) {
    final existing = deviceById(deviceId);
    if (existing == null) return this;
    final updated = existing.copyWith(
      tableNumber: tableNumber,
      stationId: stationId,
      clearTableNumber: clearTableNumber,
      clearStationId: clearStationId,
    );
    return copyWith(
      devices: [
        for (final device in devices)
          if (device.id == deviceId) updated else device,
      ],
    );
  }

  Map<String, dynamic> toJson() => {
        'devices': devices.map((d) => d.toJson()).toList(),
        'autoDiscoverOnLaunch': autoDiscoverOnLaunch,
      };

  factory QuikotDevicePreferences.fromJson(Map<String, dynamic> json) {
    final defaults = QuikotDevicePreferences.defaults();
    final raw = json['devices'];
    final devices = <SavedQuikotDevice>[];
    if (raw is List) {
      for (final entry in raw) {
        if (entry is Map<String, dynamic>) {
          final device = SavedQuikotDevice.fromJson(entry);
          if (device.id.isNotEmpty) devices.add(device);
        } else if (entry is Map) {
          final device =
              SavedQuikotDevice.fromJson(Map<String, dynamic>.from(entry));
          if (device.id.isNotEmpty) devices.add(device);
        }
      }
    }
    return QuikotDevicePreferences(
      devices: devices,
      autoDiscoverOnLaunch: json['autoDiscoverOnLaunch'] as bool? ??
          defaults.autoDiscoverOnLaunch,
    );
  }

  QuikotDevicePreferences copyWith({
    List<SavedQuikotDevice>? devices,
    bool? autoDiscoverOnLaunch,
  }) {
    return QuikotDevicePreferences(
      devices: devices ?? this.devices,
      autoDiscoverOnLaunch:
          autoDiscoverOnLaunch ?? this.autoDiscoverOnLaunch,
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! QuikotDevicePreferences) return false;
    if (other.autoDiscoverOnLaunch != autoDiscoverOnLaunch) return false;
    if (other.devices.length != devices.length) return false;
    for (var i = 0; i < devices.length; i++) {
      if (other.devices[i] != devices[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(devices), autoDiscoverOnLaunch);
}
