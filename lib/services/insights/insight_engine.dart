import '../../models/insights/insight.dart';
import '../../models/owner/owner_analytics_snapshot.dart';
import '../../models/reports/sales_report.dart';
import '../../models/sales/sales_analytics.dart';
import '../../utils/currency_formatter.dart';

/// Pure heuristic rules over ledger aggregates — no LLM, no writes.
abstract final class InsightEngine {
  static List<Insight> derive({
    required OwnerAnalyticsSnapshot current,
    required RangeSalesSummary priorRange,
    required List<HourlySalesBucket> hourly,
    required List<TopItemStat> topItems,
    required Map<String, bool> featureFlags,
    String windowLabel = 'Last 7 Days',
  }) {
    final insights = <Insight>[];

    if (current.range.isEmpty && current.today.isEmpty) {
      insights.add(
        const Insight(
          id: 'empty_ledger',
          kind: InsightKind.emptyLedger,
          severity: InsightSeverity.info,
          title: 'No sales in window',
          body:
              'Insights will appear after completed payments land in the '
              'local sales ledger.',
        ),
      );
      return insights;
    }

    _salesTrend(insights, current.range, priorRange, windowLabel);
    _ticketSize(insights, current.range, priorRange);
    _peakHours(insights, hourly);
    _paymentMix(insights, current.paymentBreakdown);
    _topItems(insights, topItems);
    _quietOrBusyToday(insights, current);
    _featureHealth(insights, featureFlags);

    return insights;
  }

  static void _salesTrend(
    List<Insight> out,
    RangeSalesSummary current,
    RangeSalesSummary prior,
    String windowLabel,
  ) {
    if (current.isEmpty) return;
    if (prior.isEmpty || prior.revenue <= 0) {
      out.add(
        Insight(
          id: 'trend_baseline',
          kind: InsightKind.salesTrend,
          severity: InsightSeverity.info,
          title: 'Baseline window',
          body:
              '$windowLabel has ${current.orderCount} tickets. '
              'Compare against the next period for trend direction.',
          metricLabel: 'Revenue',
          metricValue: CurrencyFormatter.format(current.revenue),
        ),
      );
      return;
    }
    final delta = ((current.revenue - prior.revenue) / prior.revenue) * 100;
    final abs = delta.abs();
    if (abs < 5) {
      out.add(
        Insight(
          id: 'trend_flat',
          kind: InsightKind.salesTrend,
          severity: InsightSeverity.info,
          title: 'Sales holding steady',
          body:
              '$windowLabel revenue is within 5% of the prior window '
              '(${CurrencyFormatter.format(prior.revenue)} → '
              '${CurrencyFormatter.format(current.revenue)}).',
          metricLabel: 'Change',
          metricValue: '${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(1)}%',
        ),
      );
      return;
    }
    final up = delta > 0;
    out.add(
      Insight(
        id: up ? 'trend_up' : 'trend_down',
        kind: InsightKind.salesTrend,
        severity: up ? InsightSeverity.positive : InsightSeverity.warning,
        title: up ? 'Revenue trending up' : 'Revenue trending down',
        body:
            '$windowLabel is ${abs.toStringAsFixed(1)}% '
            '${up ? 'above' : 'below'} the prior window.',
        metricLabel: 'Change',
        metricValue: '${up ? '+' : ''}${delta.toStringAsFixed(1)}%',
      ),
    );
  }

  static void _ticketSize(
    List<Insight> out,
    RangeSalesSummary current,
    RangeSalesSummary prior,
  ) {
    if (current.isEmpty || current.averageBill <= 0) return;
    if (prior.isEmpty || prior.averageBill <= 0) {
      out.add(
        Insight(
          id: 'avg_ticket',
          kind: InsightKind.ticketSize,
          severity: InsightSeverity.info,
          title: 'Average ticket',
          body: 'Typical completed ticket in this window.',
          metricLabel: 'Avg bill',
          metricValue: CurrencyFormatter.format(current.averageBill),
        ),
      );
      return;
    }
    final delta =
        ((current.averageBill - prior.averageBill) / prior.averageBill) * 100;
    out.add(
      Insight(
        id: 'avg_ticket_delta',
        kind: InsightKind.ticketSize,
        severity: delta.abs() >= 10
            ? (delta > 0 ? InsightSeverity.positive : InsightSeverity.warning)
            : InsightSeverity.info,
        title: 'Ticket size ${delta >= 0 ? 'up' : 'down'}',
        body:
            'Average bill moved ${delta.abs().toStringAsFixed(1)}% vs prior '
            'window.',
        metricLabel: 'Avg bill',
        metricValue: CurrencyFormatter.format(current.averageBill),
      ),
    );
  }

  static void _peakHours(List<Insight> out, List<HourlySalesBucket> hourly) {
    if (hourly.isEmpty) return;
    final sorted = [...hourly]
      ..sort((a, b) => b.revenue.compareTo(a.revenue));
    final top = sorted.take(2).toList();
    final labels = [
      for (final b in top) _hourLabel(b.hour),
    ].join(' and ');
    out.add(
      Insight(
        id: 'peak_hours',
        kind: InsightKind.peakHours,
        severity: InsightSeverity.info,
        title: 'Peak sales hours',
        body:
            'Highest revenue clustered around $labels '
            '(${top.first.orderCount} tickets in the top hour).',
        metricLabel: 'Top hour',
        metricValue: CurrencyFormatter.format(top.first.revenue),
      ),
    );
  }

  static void _paymentMix(
    List<Insight> out,
    List<PaymentBreakdownRow> breakdown,
  ) {
    if (breakdown.isEmpty) return;
    final sorted = [...breakdown]
      ..sort((a, b) => b.percentage.compareTo(a.percentage));
    final top = sorted.first;
    if (top.percentage >= 70) {
      out.add(
        Insight(
          id: 'payment_dominant',
          kind: InsightKind.paymentMix,
          severity: InsightSeverity.info,
          title: '${top.method} dominates payments',
          body:
              '${top.percentage.toStringAsFixed(0)}% of window revenue is '
              '${top.method}. Consider staffing or QR readiness around that mix.',
          metricLabel: 'Share',
          metricValue: '${top.percentage.toStringAsFixed(0)}%',
        ),
      );
    } else {
      out.add(
        Insight(
          id: 'payment_mix',
          kind: InsightKind.paymentMix,
          severity: InsightSeverity.info,
          title: 'Payment mix',
          body:
              'Top method is ${top.method} at '
              '${top.percentage.toStringAsFixed(0)}% of revenue.',
          metricLabel: top.method,
          metricValue: CurrencyFormatter.format(top.revenue),
        ),
      );
    }
  }

  static void _topItems(List<Insight> out, List<TopItemStat> items) {
    if (items.isEmpty) return;
    final top = items.first;
    final runners = items.skip(1).take(2).map((i) => i.name).join(', ');
    out.add(
      Insight(
        id: 'top_items',
        kind: InsightKind.topItems,
        severity: InsightSeverity.positive,
        title: 'Top seller: ${top.name}',
        body: runners.isEmpty
            ? '${top.quantity} sold in window.'
            : '${top.quantity} sold. Also strong: $runners.',
        metricLabel: 'Revenue',
        metricValue: CurrencyFormatter.format(top.revenue),
      ),
    );
  }

  static void _quietOrBusyToday(
    List<Insight> out,
    OwnerAnalyticsSnapshot current,
  ) {
    if (current.today.isEmpty || current.range.isEmpty) return;
    // Approximate daily average from the selected window (typically 7 days).
    final avgDailyRevenue = current.range.revenue / 7;
    if (avgDailyRevenue <= 0) return;
    final ratio = current.today.revenue / avgDailyRevenue;
    if (ratio <= 0.5 && current.today.orderCount > 0) {
      out.add(
        Insight(
          id: 'quiet_day',
          kind: InsightKind.quietDay,
          severity: InsightSeverity.warning,
          title: 'Quieter than usual today',
          body:
              "Today's revenue is under half the recent daily average "
              '(${CurrencyFormatter.format(avgDailyRevenue)}).',
          metricLabel: 'Today',
          metricValue: CurrencyFormatter.format(current.today.revenue),
        ),
      );
    } else if (ratio >= 1.5) {
      out.add(
        Insight(
          id: 'busy_day',
          kind: InsightKind.quietDay,
          severity: InsightSeverity.positive,
          title: 'Strong day so far',
          body:
              "Today's revenue is well above the recent daily average "
              '(${CurrencyFormatter.format(avgDailyRevenue)}).',
          metricLabel: 'Today',
          metricValue: CurrencyFormatter.format(current.today.revenue),
        ),
      );
    }
  }

  static void _featureHealth(
    List<Insight> out,
    Map<String, bool> featureFlags,
  ) {
    final tips = <String>[];
    if (featureFlags['kitchenPrinter'] != true) {
      tips.add('Kitchen printer flag is off');
    }
    if (featureFlags['cloudBackup'] == true) {
      tips.add('Cloud backup is enabled — ledger uploads are optional');
    }
    if (featureFlags['staffAuth'] == true) {
      tips.add('Staff Auth is on — PIN gates apply at the edge');
    }
    if (tips.isEmpty) {
      out.add(
        const Insight(
          id: 'feature_ok',
          kind: InsightKind.featureHealth,
          severity: InsightSeverity.info,
          title: 'Config looks standard',
          body:
              'Core sales/reports modules drive reporting. Enable optional '
              'hardware or auth flags as needed.',
        ),
      );
      return;
    }
    out.add(
      Insight(
        id: 'feature_notes',
        kind: InsightKind.featureHealth,
        severity: InsightSeverity.info,
        title: 'Feature notes',
        body: '${tips.join('. ')}.',
      ),
    );
  }

  static String _hourLabel(int hour) {
    final h12 = hour % 12 == 0 ? 12 : hour % 12;
    final suffix = hour < 12 ? 'AM' : 'PM';
    return '$h12$suffix';
  }
}
