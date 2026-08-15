import 'package:sqflite/sqflite.dart';

import '../../models/reports/sales_report.dart';
import '../../models/sale.dart';
import '../../models/sale_item.dart';
import '../../models/sales/sales_analytics.dart';
import 'database_service.dart';

/// Persistence for immutable financial sales (ledger).
class SaleRepository {
  Future<DatabaseExecutor> _executor([DatabaseExecutor? executor]) async {
    return executor ?? await DatabaseService.instance.database;
  }

  /// Inserts [sale] and its line items. Pass [executor] inside a transaction.
  Future<void> insertSale(Sale sale, {DatabaseExecutor? executor}) async {
    final db = await _executor(executor);
    await db.insert('sales', sale.toMap());
    for (final item in sale.items) {
      await db.insert('sale_items', item.toMap(sale.saleId));
    }
  }

  /// Inserts [sale] only if [Sale.saleId] is absent (unique PK guard).
  ///
  /// Returns `true` when a new ledger row was written; `false` when this
  /// payment was already recorded (idempotent retry / race loser).
  Future<bool> insertSaleIfAbsent(
    Sale sale, {
    DatabaseExecutor? executor,
  }) async {
    final db = await _executor(executor);
    final existing = await db.query(
      'sales',
      columns: ['sale_id'],
      where: 'sale_id = ?',
      whereArgs: [sale.saleId],
      limit: 1,
    );
    if (existing.isNotEmpty) return false;
    try {
      await db.insert(
        'sales',
        sale.toMap(),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
      for (final item in sale.items) {
        await db.insert('sale_items', item.toMap(sale.saleId));
      }
      return true;
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) return false;
      rethrow;
    }
  }

  Future<Sale?> fetchSaleById(String saleId) async {
    final db = await DatabaseService.instance.database;
    final rows = await db.query(
      'sales',
      where: 'sale_id = ?',
      whereArgs: [saleId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final items = await _fetchItemsForSale(db, saleId);
    return Sale.fromMap(rows.first, items: items);
  }

  Future<List<Sale>> fetchSalesForDate(String paidDate) async {
    final db = await DatabaseService.instance.database;
    final rows = await db.query(
      'sales',
      where: 'paid_date = ? AND status = ?',
      whereArgs: [paidDate, 'completed'],
      orderBy: 'paid_at ASC',
    );
    return _hydrate(db, rows);
  }

  Future<List<Sale>> fetchSalesBetween({
    required DateTime fromInclusive,
    required DateTime toExclusive,
  }) async {
    final db = await DatabaseService.instance.database;
    final rows = await db.query(
      'sales',
      where: 'paid_at >= ? AND paid_at < ? AND status = ?',
      whereArgs: [
        fromInclusive.millisecondsSinceEpoch,
        toExclusive.millisecondsSinceEpoch,
        'completed',
      ],
      orderBy: 'paid_at ASC',
    );
    return _hydrate(db, rows);
  }

  Future<double> sumGrandTotalForDate(String paidDate) async {
    final db = await DatabaseService.instance.database;
    final result = await db.rawQuery(
      '''
SELECT COALESCE(SUM(grand_total), 0) AS total
FROM sales
WHERE paid_date = ? AND status = ?
''',
      [paidDate, 'completed'],
    );
    return (result.first['total'] as num?)?.toDouble() ?? 0;
  }

  Future<int> countSalesForDate(String paidDate) async {
    final db = await DatabaseService.instance.database;
    final result = await db.rawQuery(
      '''
SELECT COUNT(*) AS c
FROM sales
WHERE paid_date = ? AND status = ?
''',
      [paidDate, 'completed'],
    );
    return (result.first['c'] as int?) ?? 0;
  }

  Future<Map<String, double>> sumByPaymentMethodForDate(String paidDate) async {
    final db = await DatabaseService.instance.database;
    final rows = await db.rawQuery(
      '''
SELECT payment_method, COALESCE(SUM(grand_total), 0) AS total
FROM sales
WHERE paid_date = ? AND status = ?
GROUP BY payment_method
''',
      [paidDate, 'completed'],
    );
    final map = <String, double>{};
    for (final row in rows) {
      map[row['payment_method'] as String] =
          (row['total'] as num).toDouble();
    }
    return map;
  }

  /// Sale headers for a day (no line items — hydrate via [fetchSaleById]).
  Future<List<Sale>> fetchSaleHeadersForDate(String paidDate) async {
    final db = await DatabaseService.instance.database;
    final rows = await db.query(
      'sales',
      where: 'paid_date = ? AND status = ?',
      whereArgs: [paidDate, 'completed'],
      orderBy: 'paid_at ASC',
    );
    return rows.map((row) => Sale.fromMap(row)).toList();
  }

  /// Aggregated daily KPIs from the ledger (single query).
  Future<DailySalesSummary> fetchDailySummary(String paidDate) async {
    final db = await DatabaseService.instance.database;
    final result = await db.rawQuery(
      '''
SELECT
  COUNT(*) AS order_count,
  COALESCE(SUM(grand_total), 0) AS revenue,
  COALESCE(SUM(subtotal), 0) AS subtotal,
  COALESCE(SUM(tax_amount), 0) AS tax_collected,
  COALESCE(MAX(grand_total), 0) AS highest_bill,
  COALESCE(MIN(grand_total), 0) AS lowest_bill
FROM sales
WHERE paid_date = ? AND status = ?
''',
      [paidDate, 'completed'],
    );
    final row = result.first;
    final orderCount = (row['order_count'] as int?) ?? 0;
    final revenue = (row['revenue'] as num?)?.toDouble() ?? 0;
    if (orderCount == 0) return DailySalesSummary.empty(paidDate);
    return DailySalesSummary(
      paidDate: paidDate,
      revenue: revenue,
      subtotal: (row['subtotal'] as num?)?.toDouble() ?? 0,
      taxCollected: (row['tax_collected'] as num?)?.toDouble() ?? 0,
      orderCount: orderCount,
      averageBill: revenue / orderCount,
      highestBill: (row['highest_bill'] as num?)?.toDouble() ?? 0,
      lowestBill: (row['lowest_bill'] as num?)?.toDouble() ?? 0,
    );
  }

  /// Payment-method breakdown with counts and revenue share.
  Future<List<PaymentBreakdownRow>> fetchPaymentBreakdown(
    String paidDate,
  ) async {
    final db = await DatabaseService.instance.database;
    final rows = await db.rawQuery(
      '''
SELECT
  payment_method,
  COUNT(*) AS txn_count,
  COALESCE(SUM(grand_total), 0) AS total
FROM sales
WHERE paid_date = ? AND status = ?
GROUP BY payment_method
ORDER BY total DESC
''',
      [paidDate, 'completed'],
    );
    final dayTotal = rows.fold<double>(
      0,
      (sum, row) => sum + ((row['total'] as num?)?.toDouble() ?? 0),
    );
    return rows.map((row) {
      final revenue = (row['total'] as num?)?.toDouble() ?? 0;
      return PaymentBreakdownRow(
        method: row['payment_method'] as String? ?? '',
        revenue: revenue,
        transactionCount: (row['txn_count'] as int?) ?? 0,
        percentage: dayTotal <= 0 ? 0 : (revenue / dayTotal) * 100,
      );
    }).toList();
  }

  /// Day-keyed calendar totals for [year]/[month] (1–12).
  ///
  /// Keys are day-of-month integers that had at least one completed sale.
  Future<Map<int, CalendarDayStats>> fetchMonthlyCalendar({
    required int year,
    required int month,
  }) async {
    final start = DateTime(year, month, 1);
    final end = DateTime(year, month + 1, 1);
    final startDate = Sale.formatPaidDate(start);
    final endDate = Sale.formatPaidDate(end);

    final db = await DatabaseService.instance.database;
    final rows = await db.rawQuery(
      '''
SELECT
  paid_date,
  COUNT(*) AS order_count,
  COALESCE(SUM(grand_total), 0) AS revenue
FROM sales
WHERE paid_date >= ? AND paid_date < ? AND status = ?
GROUP BY paid_date
ORDER BY paid_date ASC
''',
      [startDate, endDate, 'completed'],
    );

    final map = <int, CalendarDayStats>{};
    for (final row in rows) {
      final paidDate = row['paid_date'] as String;
      final day = int.tryParse(paidDate.split('-').last) ?? 0;
      if (day <= 0) continue;
      map[day] = CalendarDayStats(
        paidDate: paidDate,
        day: day,
        revenue: (row['revenue'] as num?)?.toDouble() ?? 0,
        orderCount: (row['order_count'] as int?) ?? 0,
      );
    }
    return map;
  }

  /// Sale headers for an inclusive `paid_date` range (optional payment filter).
  Future<List<Sale>> fetchSaleHeadersInRange({
    required String fromDate,
    required String toDate,
    String? paymentMethod,
  }) async {
    final db = await DatabaseService.instance.database;
    final filter = _rangeFilter(
      fromDate: fromDate,
      toDate: toDate,
      paymentMethod: paymentMethod,
    );
    final rows = await db.query(
      'sales',
      where: filter.where,
      whereArgs: filter.args,
      orderBy: 'paid_at ASC',
    );
    return rows.map((row) => Sale.fromMap(row)).toList();
  }

  /// Aggregated KPIs for an inclusive date range.
  Future<RangeSalesSummary> fetchRangeSummary({
    required String fromDate,
    required String toDate,
    String? paymentMethod,
  }) async {
    final db = await DatabaseService.instance.database;
    final filter = _rangeFilter(
      fromDate: fromDate,
      toDate: toDate,
      paymentMethod: paymentMethod,
    );
    final result = await db.rawQuery(
      '''
SELECT
  COUNT(*) AS order_count,
  COALESCE(SUM(grand_total), 0) AS revenue,
  COALESCE(SUM(subtotal), 0) AS subtotal,
  COALESCE(SUM(tax_amount), 0) AS tax_collected
FROM sales
WHERE ${filter.where}
''',
      filter.args,
    );
    final row = result.first;
    final orderCount = (row['order_count'] as int?) ?? 0;
    final revenue = (row['revenue'] as num?)?.toDouble() ?? 0;
    if (orderCount == 0) {
      return RangeSalesSummary.empty(fromDate: fromDate, toDate: toDate);
    }
    return RangeSalesSummary(
      fromDate: fromDate,
      toDate: toDate,
      revenue: revenue,
      subtotal: (row['subtotal'] as num?)?.toDouble() ?? 0,
      taxCollected: (row['tax_collected'] as num?)?.toDouble() ?? 0,
      orderCount: orderCount,
      averageBill: revenue / orderCount,
    );
  }

  /// Payment-method breakdown across an inclusive date range.
  Future<List<PaymentBreakdownRow>> fetchPaymentBreakdownInRange({
    required String fromDate,
    required String toDate,
    String? paymentMethod,
  }) async {
    final db = await DatabaseService.instance.database;
    final filter = _rangeFilter(
      fromDate: fromDate,
      toDate: toDate,
      paymentMethod: paymentMethod,
    );
    final rows = await db.rawQuery(
      '''
SELECT
  payment_method,
  COUNT(*) AS txn_count,
  COALESCE(SUM(grand_total), 0) AS total
FROM sales
WHERE ${filter.where}
GROUP BY payment_method
ORDER BY total DESC
''',
      filter.args,
    );
    final dayTotal = rows.fold<double>(
      0,
      (sum, row) => sum + ((row['total'] as num?)?.toDouble() ?? 0),
    );
    return rows.map((row) {
      final revenue = (row['total'] as num?)?.toDouble() ?? 0;
      return PaymentBreakdownRow(
        method: row['payment_method'] as String? ?? '',
        revenue: revenue,
        transactionCount: (row['txn_count'] as int?) ?? 0,
        percentage: dayTotal <= 0 ? 0 : (revenue / dayTotal) * 100,
      );
    }).toList();
  }

  /// Per-day totals within an inclusive date range.
  Future<List<CalendarDayStats>> fetchDailyBreakdownInRange({
    required String fromDate,
    required String toDate,
    String? paymentMethod,
  }) async {
    final db = await DatabaseService.instance.database;
    final filter = _rangeFilter(
      fromDate: fromDate,
      toDate: toDate,
      paymentMethod: paymentMethod,
    );
    final rows = await db.rawQuery(
      '''
SELECT
  paid_date,
  COUNT(*) AS order_count,
  COALESCE(SUM(grand_total), 0) AS revenue
FROM sales
WHERE ${filter.where}
GROUP BY paid_date
ORDER BY paid_date ASC
''',
      filter.args,
    );

    return rows.map((row) {
      final paidDate = row['paid_date'] as String;
      final day = int.tryParse(paidDate.split('-').last) ?? 0;
      return CalendarDayStats(
        paidDate: paidDate,
        day: day,
        revenue: (row['revenue'] as num?)?.toDouble() ?? 0,
        orderCount: (row['order_count'] as int?) ?? 0,
      );
    }).toList();
  }

  /// Hour-of-day buckets from completed sales in an inclusive date range.
  ///
  /// Read-only; uses local calendar hours from `paid_at`.
  Future<List<HourlySalesBucket>> fetchHourlyBreakdownInRange({
    required String fromDate,
    required String toDate,
  }) async {
    final headers = await fetchSaleHeadersInRange(
      fromDate: fromDate,
      toDate: toDate,
    );
    final byHour = <int, ({double revenue, int count})>{};
    for (final sale in headers) {
      final hour = sale.paidAt.hour;
      final prev = byHour[hour];
      byHour[hour] = (
        revenue: (prev?.revenue ?? 0) + sale.grandTotal,
        count: (prev?.count ?? 0) + 1,
      );
    }
    final hours = byHour.keys.toList()..sort();
    return [
      for (final hour in hours)
        HourlySalesBucket(
          hour: hour,
          revenue: byHour[hour]!.revenue,
          orderCount: byHour[hour]!.count,
        ),
    ];
  }

  /// Top menu lines by quantity in an inclusive date range (ledger join).
  Future<List<TopItemStat>> fetchTopItemsInRange({
    required String fromDate,
    required String toDate,
    int limit = 5,
  }) async {
    final db = await DatabaseService.instance.database;
    final rows = await db.rawQuery(
      '''
SELECT
  si.name AS name,
  si.menu_item_id AS menu_item_id,
  COALESCE(SUM(si.quantity), 0) AS qty,
  COALESCE(SUM(si.line_total), 0) AS revenue
FROM sale_items si
INNER JOIN sales s ON s.sale_id = si.sale_id
WHERE s.paid_date >= ? AND s.paid_date <= ? AND s.status = ?
GROUP BY si.name, si.menu_item_id
ORDER BY qty DESC, revenue DESC
LIMIT ?
''',
      [fromDate, toDate, 'completed', limit],
    );
    return [
      for (final row in rows)
        TopItemStat(
          name: row['name']?.toString() ?? '',
          quantity: (row['qty'] as num?)?.toInt() ?? 0,
          revenue: (row['revenue'] as num?)?.toDouble() ?? 0,
          menuItemId: row['menu_item_id']?.toString(),
        ),
    ];
  }

  ({String where, List<Object?> args}) _rangeFilter({
    required String fromDate,
    required String toDate,
    String? paymentMethod,
  }) {
    final args = <Object?>[fromDate, toDate, 'completed'];
    var where = 'paid_date >= ? AND paid_date <= ? AND status = ?';
    if (paymentMethod != null && paymentMethod.trim().isNotEmpty) {
      where = '$where AND payment_method = ?';
      args.add(paymentMethod.trim());
    }
    return (where: where, args: args);
  }

  Future<List<Sale>> _hydrate(
    DatabaseExecutor db,
    List<Map<String, Object?>> rows,
  ) async {
    final sales = <Sale>[];
    for (final row in rows) {
      final saleId = row['sale_id'] as String;
      final items = await _fetchItemsForSale(db, saleId);
      sales.add(Sale.fromMap(row, items: items));
    }
    return sales;
  }

  Future<List<SaleItem>> _fetchItemsForSale(
    DatabaseExecutor db,
    String saleId,
  ) async {
    final itemRows = await db.query(
      'sale_items',
      where: 'sale_id = ?',
      whereArgs: [saleId],
      orderBy: 'id ASC',
    );
    return itemRows.map(SaleItem.fromMap).toList();
  }
}
