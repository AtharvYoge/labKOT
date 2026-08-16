import '../../models/owner/owner_analytics_snapshot.dart';
import '../../models/reports/sales_report.dart';
import '../../models/sale.dart';
import '../configuration/configuration_service.dart';
import '../database/sale_repository.dart';
import '../reports/report_service.dart';

/// Loads ledger analytics for the owner dashboard (read-only).
///
/// Never touches OrderService / kitchen / billing queues.
class OwnerAnalyticsService {
  OwnerAnalyticsService({
    SaleRepository? saleRepository,
    ReportService? reportService,
    ConfigurationService? configuration,
  }) : _sales = saleRepository ?? SaleRepository(),
       _reports =
           reportService ?? ReportService(saleRepository: saleRepository),
       _configuration = configuration ?? ConfigurationService.instance;

  final SaleRepository _sales;
  final ReportService _reports;
  final ConfigurationService _configuration;

  /// Today + trailing range snapshot for Runtime `ownerAnalytics` extra.
  Future<OwnerAnalyticsSnapshot> load({
    QuickReportPreset rangePreset = QuickReportPreset.last7Days,
    DateTime? now,
  }) async {
    final clock = now ?? DateTime.now();
    final todayKey = Sale.formatPaidDate(clock);
    final today = await _sales.fetchDailySummary(todayKey);

    final filter = ReportFilter.fromPreset(rangePreset, now: clock);
    final report = await _reports.buildReport(
      filter: filter,
      preset: rangePreset,
      restaurantName: _configuration.restaurant.name,
    );

    return OwnerAnalyticsSnapshot(
      asOf: clock,
      today: today,
      range: report.summary,
      paymentBreakdown: report.paymentBreakdown,
      recentTransactionCount: report.transactions.length,
      presetLabel: rangePreset.label,
      locationId: _configuration.activeLocationId,
    );
  }
}
