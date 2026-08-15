/// Aggregated financial totals for one calendar day from the sales ledger.
class DailySalesSummary {
  const DailySalesSummary({
    required this.paidDate,
    required this.revenue,
    required this.subtotal,
    required this.taxCollected,
    required this.orderCount,
    required this.averageBill,
    required this.highestBill,
    required this.lowestBill,
  });

  final String paidDate;
  final double revenue;
  final double subtotal;
  final double taxCollected;
  final int orderCount;
  final double averageBill;
  final double highestBill;
  final double lowestBill;

  bool get isEmpty => orderCount == 0;

  factory DailySalesSummary.empty(String paidDate) {
    return DailySalesSummary(
      paidDate: paidDate,
      revenue: 0,
      subtotal: 0,
      taxCollected: 0,
      orderCount: 0,
      averageBill: 0,
      highestBill: 0,
      lowestBill: 0,
    );
  }
}

/// One payment-method slice for a day.
class PaymentBreakdownRow {
  const PaymentBreakdownRow({
    required this.method,
    required this.revenue,
    required this.transactionCount,
    required this.percentage,
  });

  final String method;
  final double revenue;
  final int transactionCount;

  /// 0–100 share of day revenue.
  final double percentage;
}

/// Per-day totals for monthly calendar cells.
class CalendarDayStats {
  const CalendarDayStats({
    required this.paidDate,
    required this.day,
    required this.revenue,
    required this.orderCount,
  });

  final String paidDate;
  final int day;
  final double revenue;
  final int orderCount;

  bool get hasSales => orderCount > 0;
}

/// Hour-of-day revenue bucket (local clock, 0–23).
class HourlySalesBucket {
  const HourlySalesBucket({
    required this.hour,
    required this.revenue,
    required this.orderCount,
  });

  final int hour;
  final double revenue;
  final int orderCount;
}

/// Top-selling menu line from the ledger.
class TopItemStat {
  const TopItemStat({
    required this.name,
    required this.quantity,
    required this.revenue,
    this.menuItemId,
  });

  final String name;
  final int quantity;
  final double revenue;
  final String? menuItemId;
}
