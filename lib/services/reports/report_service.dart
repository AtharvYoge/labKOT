import '../../models/reports/sales_report.dart';
import '../../models/sale.dart';
import '../database/sale_repository.dart';

/// Builds [SalesReport] snapshots from the immutable sales ledger.
class ReportService {
  ReportService({SaleRepository? saleRepository})
      : _sales = saleRepository ?? SaleRepository();

  final SaleRepository _sales;

  /// Default display name until Studio branding (Step 5).
  static const defaultRestaurantName = 'LabKOT Restaurant';

  Future<SalesReport> buildReport({
    required ReportFilter filter,
    required QuickReportPreset preset,
    String restaurantName = defaultRestaurantName,
  }) async {
    final from = _dateOnly(filter.fromDate);
    final to = _dateOnly(filter.toDate);
    final normalized = from.isAfter(to)
        ? ReportFilter(
            fromDate: to,
            toDate: from,
            paymentMethod: filter.paymentMethod,
          )
        : ReportFilter(
            fromDate: from,
            toDate: to,
            paymentMethod: filter.paymentMethod,
          );

    final fromKey = Sale.formatPaidDate(normalized.fromDate);
    final toKey = Sale.formatPaidDate(normalized.toDate);
    final method = normalized.hasPaymentFilter
        ? normalized.paymentMethod!.trim()
        : null;

    final summary = await _sales.fetchRangeSummary(
      fromDate: fromKey,
      toDate: toKey,
      paymentMethod: method,
    );
    final breakdown = await _sales.fetchPaymentBreakdownInRange(
      fromDate: fromKey,
      toDate: toKey,
      paymentMethod: method,
    );
    final daily = await _sales.fetchDailyBreakdownInRange(
      fromDate: fromKey,
      toDate: toKey,
      paymentMethod: method,
    );
    final transactions = await _sales.fetchSaleHeadersInRange(
      fromDate: fromKey,
      toDate: toKey,
      paymentMethod: method,
    );

    return SalesReport(
      filter: normalized,
      preset: preset,
      summary: summary,
      paymentBreakdown: breakdown,
      dailyBreakdown: daily,
      transactions: transactions,
      restaurantName: restaurantName,
    );
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
}
