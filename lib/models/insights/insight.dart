/// Deterministic insight derived from ledger / config reads (not generative AI).
enum InsightSeverity { info, positive, warning, critical }

enum InsightKind {
  salesTrend,
  peakHours,
  paymentMix,
  ticketSize,
  topItems,
  quietDay,
  featureHealth,
  emptyLedger,
}

class Insight {
  const Insight({
    required this.id,
    required this.kind,
    required this.severity,
    required this.title,
    required this.body,
    this.metricLabel,
    this.metricValue,
  });

  final String id;
  final InsightKind kind;
  final InsightSeverity severity;
  final String title;
  final String body;
  final String? metricLabel;
  final String? metricValue;

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'severity': severity.name,
        'title': title,
        'body': body,
        if (metricLabel != null) 'metricLabel': metricLabel,
        if (metricValue != null) 'metricValue': metricValue,
      };

  factory Insight.fromJson(Map<String, dynamic> json) {
    return Insight(
      id: json['id']?.toString() ?? '',
      kind: InsightKind.values.firstWhere(
        (k) => k.name == json['kind'],
        orElse: () => InsightKind.featureHealth,
      ),
      severity: InsightSeverity.values.firstWhere(
        (s) => s.name == json['severity'],
        orElse: () => InsightSeverity.info,
      ),
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      metricLabel: json['metricLabel']?.toString(),
      metricValue: json['metricValue']?.toString(),
    );
  }
}

/// Snapshot of rule-based insights for Owner Runtime / LAN.
class AiInsightsSnapshot {
  const AiInsightsSnapshot({
    required this.asOf,
    required this.insights,
    required this.windowLabel,
    this.locationId,
  });

  final DateTime asOf;
  final List<Insight> insights;
  final String windowLabel;
  final String? locationId;

  bool get isEmpty => insights.isEmpty;

  factory AiInsightsSnapshot.empty({DateTime? asOf, String? locationId}) {
    return AiInsightsSnapshot(
      asOf: asOf ?? DateTime.now(),
      insights: const [],
      windowLabel: 'Last 7 Days',
      locationId: locationId,
    );
  }

  Map<String, dynamic> toJson() => {
        'asOf': asOf.millisecondsSinceEpoch,
        'windowLabel': windowLabel,
        if (locationId != null) 'locationId': locationId,
        'insights': [for (final i in insights) i.toJson()],
      };

  factory AiInsightsSnapshot.fromJson(Map<String, dynamic> json) {
    final raw = json['insights'];
    final list = <Insight>[];
    if (raw is List) {
      for (final entry in raw) {
        if (entry is Map<String, dynamic>) {
          list.add(Insight.fromJson(entry));
        } else if (entry is Map) {
          list.add(Insight.fromJson(Map<String, dynamic>.from(entry)));
        }
      }
    }
    final asOfMs = (json['asOf'] as num?)?.toInt();
    return AiInsightsSnapshot(
      asOf: asOfMs == null
          ? DateTime.now()
          : DateTime.fromMillisecondsSinceEpoch(asOfMs),
      insights: list,
      windowLabel: json['windowLabel']?.toString() ?? 'Last 7 Days',
      locationId: json['locationId']?.toString(),
    );
  }
}
