import '../sales/sales_analytics.dart';
import '../sale.dart';

/// Ready-made report presets for the Counter reporting workspace.
enum QuickReportPreset { todayClosing, yesterday, last7Days, thisMonth, custom }

extension QuickReportPresetX on QuickReportPreset {
  String get label {
    switch (this) {
      case QuickReportPreset.todayClosing:
        return "Today's Closing";
      case QuickReportPreset.yesterday:
        return 'Yesterday';
      case QuickReportPreset.last7Days:
        return 'Last 7 Days';
      case QuickReportPreset.thisMonth:
        return 'This Month';
      case QuickReportPreset.custom:
        return 'Custom Range';
    }
  }
}

/// Filter state for report generation (extensible for future filters).
class ReportFilter {
  const ReportFilter({
    required this.fromDate,
    required this.toDate,
    this.paymentMethod,
  });

  /// Inclusive local calendar start (`YYYY-MM-DD` via [Sale.formatPaidDate]).
  final DateTime fromDate;

  /// Inclusive local calendar end.
  final DateTime toDate;

  /// `null` / empty = all methods. Otherwise ledger method name (`cash`, …).
  final String? paymentMethod;

  bool get hasPaymentFilter =>
      paymentMethod != null && paymentMethod!.trim().isNotEmpty;

  ReportFilter copyWith({
    DateTime? fromDate,
    DateTime? toDate,
    String? paymentMethod,
    bool clearPaymentMethod = false,
  }) {
    return ReportFilter(
      fromDate: fromDate ?? this.fromDate,
      toDate: toDate ?? this.toDate,
      paymentMethod: clearPaymentMethod
          ? null
          : (paymentMethod ?? this.paymentMethod),
    );
  }

  /// Resolves a preset into an inclusive date filter (local calendar).
  static ReportFilter fromPreset(
    QuickReportPreset preset, {
    DateTime? now,
    String? paymentMethod,
  }) {
    final today = now ?? DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    switch (preset) {
      case QuickReportPreset.todayClosing:
        return ReportFilter(
          fromDate: day,
          toDate: day,
          paymentMethod: paymentMethod,
        );
      case QuickReportPreset.yesterday:
        final y = day.subtract(const Duration(days: 1));
        return ReportFilter(
          fromDate: y,
          toDate: y,
          paymentMethod: paymentMethod,
        );
      case QuickReportPreset.last7Days:
        return ReportFilter(
          fromDate: day.subtract(const Duration(days: 6)),
          toDate: day,
          paymentMethod: paymentMethod,
        );
      case QuickReportPreset.thisMonth:
        return ReportFilter(
          fromDate: DateTime(day.year, day.month, 1),
          toDate: day,
          paymentMethod: paymentMethod,
        );
      case QuickReportPreset.custom:
        return ReportFilter(
          fromDate: day,
          toDate: day,
          paymentMethod: paymentMethod,
        );
    }
  }
}

/// Aggregated totals for a date range (ledger only).
class RangeSalesSummary {
  const RangeSalesSummary({
    required this.fromDate,
    required this.toDate,
    required this.revenue,
    required this.subtotal,
    required this.taxCollected,
    required this.orderCount,
    required this.averageBill,
  });

  final String fromDate;
  final String toDate;
  final double revenue;
  final double subtotal;
  final double taxCollected;
  final int orderCount;
  final double averageBill;

  bool get isEmpty => orderCount == 0;

  factory RangeSalesSummary.empty({
    required String fromDate,
    required String toDate,
  }) {
    return RangeSalesSummary(
      fromDate: fromDate,
      toDate: toDate,
      revenue: 0,
      subtotal: 0,
      taxCollected: 0,
      orderCount: 0,
      averageBill: 0,
    );
  }
}

/// Complete report snapshot for preview + export.
class SalesReport {
  const SalesReport({
    required this.filter,
    required this.preset,
    required this.summary,
    required this.paymentBreakdown,
    required this.dailyBreakdown,
    required this.transactions,
    this.restaurantName = 'LabKOT Restaurant',
  });

  final ReportFilter filter;
  final QuickReportPreset preset;
  final RangeSalesSummary summary;
  final List<PaymentBreakdownRow> paymentBreakdown;
  final List<CalendarDayStats> dailyBreakdown;
  final List<Sale> transactions;
  final String restaurantName;

  bool get isEmpty => summary.isEmpty;

  /// Cash / UPI / Card amounts (0 if absent); unknown methods ignored here.
  double revenueForMethod(String method) {
    for (final row in paymentBreakdown) {
      if (row.method == method) return row.revenue;
    }
    return 0;
  }
}
