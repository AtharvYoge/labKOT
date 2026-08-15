import '../reports/sales_report.dart';
import '../sales/sales_analytics.dart';
import '../sale.dart';

/// Ledger-backed metrics for the remote owner dashboard Runtime surface.
///
/// Parallel to [OperationsSnapshot] but never reads live orders/tables/kitchen.
/// Built from [SaleRepository] / [ReportService] only.
class OwnerAnalyticsSnapshot {
  const OwnerAnalyticsSnapshot({
    required this.asOf,
    required this.today,
    required this.range,
    required this.paymentBreakdown,
    required this.recentTransactionCount,
    required this.presetLabel,
    this.locationId,
  });

  final DateTime asOf;
  final DailySalesSummary today;
  final RangeSalesSummary range;
  final List<PaymentBreakdownRow> paymentBreakdown;

  /// Completed sales in the selected range (header count).
  final int recentTransactionCount;

  /// Human label for the range preset (e.g. "Last 7 Days").
  final String presetLabel;

  /// Optional multi-location tag (config identity only).
  final String? locationId;

  bool get hasTodaySales => !today.isEmpty;
  bool get hasRangeSales => !range.isEmpty;

  factory OwnerAnalyticsSnapshot.empty({
    DateTime? asOf,
    String? locationId,
  }) {
    final now = asOf ?? DateTime.now();
    final key = Sale.formatPaidDate(now);
    return OwnerAnalyticsSnapshot(
      asOf: now,
      today: DailySalesSummary.empty(key),
      range: RangeSalesSummary.empty(fromDate: key, toDate: key),
      paymentBreakdown: const [],
      recentTransactionCount: 0,
      presetLabel: QuickReportPreset.todayClosing.label,
      locationId: locationId,
    );
  }

  Map<String, dynamic> toJson() => {
        'asOf': asOf.millisecondsSinceEpoch,
        'today': {
          'paidDate': today.paidDate,
          'revenue': today.revenue,
          'subtotal': today.subtotal,
          'taxCollected': today.taxCollected,
          'orderCount': today.orderCount,
          'averageBill': today.averageBill,
          'highestBill': today.highestBill,
          'lowestBill': today.lowestBill,
        },
        'range': {
          'fromDate': range.fromDate,
          'toDate': range.toDate,
          'revenue': range.revenue,
          'subtotal': range.subtotal,
          'taxCollected': range.taxCollected,
          'orderCount': range.orderCount,
          'averageBill': range.averageBill,
        },
        'paymentBreakdown': [
          for (final row in paymentBreakdown)
            {
              'method': row.method,
              'revenue': row.revenue,
              'transactionCount': row.transactionCount,
              'percentage': row.percentage,
            },
        ],
        'recentTransactionCount': recentTransactionCount,
        'presetLabel': presetLabel,
        if (locationId != null) 'locationId': locationId,
      };

  factory OwnerAnalyticsSnapshot.fromJson(Map<String, dynamic> json) {
    final todayRaw = json['today'];
    final todayMap = todayRaw is Map<String, dynamic>
        ? todayRaw
        : Map<String, dynamic>.from(todayRaw as Map? ?? {});
    final rangeRaw = json['range'];
    final rangeMap = rangeRaw is Map<String, dynamic>
        ? rangeRaw
        : Map<String, dynamic>.from(rangeRaw as Map? ?? {});
    final breakdownRaw = json['paymentBreakdown'];
    final breakdown = <PaymentBreakdownRow>[];
    if (breakdownRaw is List) {
      for (final entry in breakdownRaw) {
        final map = entry is Map<String, dynamic>
            ? entry
            : Map<String, dynamic>.from(entry as Map);
        breakdown.add(
          PaymentBreakdownRow(
            method: map['method']?.toString() ?? '',
            revenue: (map['revenue'] as num?)?.toDouble() ?? 0,
            transactionCount: (map['transactionCount'] as num?)?.toInt() ?? 0,
            percentage: (map['percentage'] as num?)?.toDouble() ?? 0,
          ),
        );
      }
    }

    final asOfMs = (json['asOf'] as num?)?.toInt();
    return OwnerAnalyticsSnapshot(
      asOf: asOfMs == null
          ? DateTime.now()
          : DateTime.fromMillisecondsSinceEpoch(asOfMs),
      today: DailySalesSummary(
        paidDate: todayMap['paidDate']?.toString() ?? '',
        revenue: (todayMap['revenue'] as num?)?.toDouble() ?? 0,
        subtotal: (todayMap['subtotal'] as num?)?.toDouble() ?? 0,
        taxCollected: (todayMap['taxCollected'] as num?)?.toDouble() ?? 0,
        orderCount: (todayMap['orderCount'] as num?)?.toInt() ?? 0,
        averageBill: (todayMap['averageBill'] as num?)?.toDouble() ?? 0,
        highestBill: (todayMap['highestBill'] as num?)?.toDouble() ?? 0,
        lowestBill: (todayMap['lowestBill'] as num?)?.toDouble() ?? 0,
      ),
      range: RangeSalesSummary(
        fromDate: rangeMap['fromDate']?.toString() ?? '',
        toDate: rangeMap['toDate']?.toString() ?? '',
        revenue: (rangeMap['revenue'] as num?)?.toDouble() ?? 0,
        subtotal: (rangeMap['subtotal'] as num?)?.toDouble() ?? 0,
        taxCollected: (rangeMap['taxCollected'] as num?)?.toDouble() ?? 0,
        orderCount: (rangeMap['orderCount'] as num?)?.toInt() ?? 0,
        averageBill: (rangeMap['averageBill'] as num?)?.toDouble() ?? 0,
      ),
      paymentBreakdown: breakdown,
      recentTransactionCount:
          (json['recentTransactionCount'] as num?)?.toInt() ?? 0,
      presetLabel: json['presetLabel']?.toString() ??
          QuickReportPreset.last7Days.label,
      locationId: json['locationId']?.toString(),
    );
  }
}
