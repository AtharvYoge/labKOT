import '../../models/insights/insight.dart';
import '../../models/reports/sales_report.dart';
import '../../models/sale.dart';
import '../configuration/configuration_service.dart';
import '../database/sale_repository.dart';
import '../owner/owner_analytics_service.dart';
import 'insight_engine.dart';

/// Loads ledger data and runs [InsightEngine] — read-only, offline-first.
///
/// Does not mutate orders, workflow, or configuration.
class AiAnalyticsService {
  AiAnalyticsService({
    SaleRepository? saleRepository,
    OwnerAnalyticsService? ownerAnalytics,
    ConfigurationService? configuration,
  })  : _sales = saleRepository ?? SaleRepository(),
        _owner = ownerAnalytics ??
            OwnerAnalyticsService(saleRepository: saleRepository),
        _configuration = configuration ?? ConfigurationService.instance;

  final SaleRepository _sales;
  final OwnerAnalyticsService _owner;
  final ConfigurationService _configuration;

  bool get isEnabled => _configuration.features.isEnabled('aiInsights');

  /// Derive insights for the owner dashboard / LAN.
  Future<AiInsightsSnapshot> load({
    QuickReportPreset rangePreset = QuickReportPreset.last7Days,
    DateTime? now,
  }) async {
    final clock = now ?? DateTime.now();
    final current = await _owner.load(rangePreset: rangePreset, now: clock);

    final priorFilter = _priorWindow(rangePreset, clock);
    final prior = await _sales.fetchRangeSummary(
      fromDate: Sale.formatPaidDate(priorFilter.fromDate),
      toDate: Sale.formatPaidDate(priorFilter.toDate),
    );

    final fromKey = Sale.formatPaidDate(
      ReportFilter.fromPreset(rangePreset, now: clock).fromDate,
    );
    final toKey = Sale.formatPaidDate(
      ReportFilter.fromPreset(rangePreset, now: clock).toDate,
    );

    final hourly = await _sales.fetchHourlyBreakdownInRange(
      fromDate: fromKey,
      toDate: toKey,
    );
    final topItems = await _sales.fetchTopItemsInRange(
      fromDate: fromKey,
      toDate: toKey,
    );

    final insights = InsightEngine.derive(
      current: current,
      priorRange: prior,
      hourly: hourly,
      topItems: topItems,
      featureFlags: Map<String, bool>.from(_configuration.features.flags),
      windowLabel: rangePreset.label,
    );

    return AiInsightsSnapshot(
      asOf: clock,
      insights: insights,
      windowLabel: rangePreset.label,
      locationId: _configuration.activeLocationId,
    );
  }

  ReportFilter _priorWindow(QuickReportPreset preset, DateTime now) {
    final current = ReportFilter.fromPreset(preset, now: now);
    final length =
        current.toDate.difference(current.fromDate).inDays + 1;
    final priorTo = current.fromDate.subtract(const Duration(days: 1));
    final priorFrom = priorTo.subtract(Duration(days: length - 1));
    return ReportFilter(fromDate: priorFrom, toDate: priorTo);
  }
}
