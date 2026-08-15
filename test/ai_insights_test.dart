import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/models/insights/insight.dart';
import 'package:restaurant_pos/models/owner/owner_analytics_snapshot.dart';
import 'package:restaurant_pos/models/reports/sales_report.dart';
import 'package:restaurant_pos/models/sale.dart';
import 'package:restaurant_pos/models/sale_item.dart';
import 'package:restaurant_pos/models/sales/sales_analytics.dart';
import 'package:restaurant_pos/services/database/sale_repository.dart';
import 'package:restaurant_pos/services/insights/ai_analytics_service.dart';
import 'package:restaurant_pos/services/insights/insight_engine.dart';
import 'package:restaurant_pos/studio/component_registry.dart';

import 'support/test_database.dart';

OwnerAnalyticsSnapshot _snapshot({
  required RangeSalesSummary range,
  DailySalesSummary? today,
  List<PaymentBreakdownRow> payments = const [],
}) {
  final clock = DateTime(2026, 8, 2, 14);
  return OwnerAnalyticsSnapshot(
    asOf: clock,
    today: today ??
        DailySalesSummary(
          paidDate: '2026-08-02',
          revenue: 500,
          subtotal: 450,
          taxCollected: 50,
          orderCount: 2,
          averageBill: 250,
          highestBill: 300,
          lowestBill: 200,
        ),
    range: range,
    paymentBreakdown: payments,
    recentTransactionCount: range.orderCount,
    presetLabel: 'Last 7 Days',
  );
}

void main() {
  group('InsightEngine', () {
    test('empty ledger yields emptyLedger insight only', () {
      final insights = InsightEngine.derive(
        current: OwnerAnalyticsSnapshot.empty(),
        priorRange: RangeSalesSummary.empty(
          fromDate: '2026-07-19',
          toDate: '2026-07-25',
        ),
        hourly: const [],
        topItems: const [],
        featureFlags: const {},
      );
      expect(insights, hasLength(1));
      expect(insights.first.kind, InsightKind.emptyLedger);
    });

    test('detects revenue uptrend vs prior window', () {
      final insights = InsightEngine.derive(
        current: _snapshot(
          range: const RangeSalesSummary(
            fromDate: '2026-07-26',
            toDate: '2026-08-01',
            revenue: 12000,
            subtotal: 11000,
            taxCollected: 1000,
            orderCount: 40,
            averageBill: 300,
          ),
          payments: const [
            PaymentBreakdownRow(
              method: 'upi',
              revenue: 9000,
              transactionCount: 30,
              percentage: 75,
            ),
            PaymentBreakdownRow(
              method: 'cash',
              revenue: 3000,
              transactionCount: 10,
              percentage: 25,
            ),
          ],
        ),
        priorRange: const RangeSalesSummary(
          fromDate: '2026-07-19',
          toDate: '2026-07-25',
          revenue: 8000,
          subtotal: 7500,
          taxCollected: 500,
          orderCount: 35,
          averageBill: 228,
        ),
        hourly: const [
          HourlySalesBucket(hour: 13, revenue: 4000, orderCount: 12),
          HourlySalesBucket(hour: 20, revenue: 5000, orderCount: 15),
        ],
        topItems: const [
          TopItemStat(name: 'Butter Chicken', quantity: 22, revenue: 4400),
          TopItemStat(name: 'Naan', quantity: 40, revenue: 2000),
        ],
        featureFlags: const {'salesModule': true, 'kitchenPrinter': true},
      );

      expect(insights.any((i) => i.id == 'trend_up'), isTrue);
      expect(insights.any((i) => i.kind == InsightKind.peakHours), isTrue);
      expect(insights.any((i) => i.kind == InsightKind.paymentMix), isTrue);
      expect(insights.any((i) => i.kind == InsightKind.topItems), isTrue);
    });

    test('AiInsightsSnapshot round-trips JSON', () {
      final snap = AiInsightsSnapshot(
        asOf: DateTime(2026, 8, 2),
        insights: const [
          Insight(
            id: 'trend_up',
            kind: InsightKind.salesTrend,
            severity: InsightSeverity.positive,
            title: 'Revenue trending up',
            body: 'Up 20%',
            metricLabel: 'Change',
            metricValue: '+20.0%',
          ),
        ],
        windowLabel: 'Last 7 Days',
        locationId: 'default',
      );
      final round = AiInsightsSnapshot.fromJson(snap.toJson());
      expect(round.insights, hasLength(1));
      expect(round.insights.first.id, 'trend_up');
      expect(round.windowLabel, 'Last 7 Days');
      expect(round.locationId, 'default');
    });
  });

  group('Feature + Studio wiring', () {
    test('aiInsights flag defaults off and is labeled', () {
      final features = FeatureConfiguration.defaults();
      expect(features.isEnabled('aiInsights'), isFalse);
      expect(FeatureConfiguration.knownKeys, contains('aiInsights'));
      expect(
        FeatureConfiguration.displayLabels['aiInsights'],
        'AI Insights (ledger)',
      );
    });

    test('ownerDefaults includes dashboard.insights', () {
      final layout = DashboardConfiguration.ownerDefaults().layout;
      expect(
        layout.any((c) => c.componentId == 'dashboard.insights'),
        isTrue,
      );
    });

    test('Studio registry lists dashboard.insights', () {
      expect(
        ComponentRegistry.all.any((c) => c.id == 'dashboard.insights'),
        isTrue,
      );
    });
  });

  group('AiAnalyticsService', () {
    late SaleRepository sales;
    late AiAnalyticsService service;

    setUpAll(configureTestDatabase);

    setUp(() async {
      await resetTestDatabase();
      sales = SaleRepository();
      service = AiAnalyticsService(saleRepository: sales);
    });

    test('load derives insights from ledger without writes', () async {
      final paidAt = DateTime(2026, 8, 1, 13, 30);
      await sales.insertSale(
        Sale(
          saleId: 's1',
          orderId: 'o1',
          tableNumber: 1,
          paidAt: paidAt,
          paidDate: Sale.formatPaidDate(paidAt),
          paymentMethod: 'upi',
          subtotal: 450,
          taxAmount: 50,
          taxRate: 0.1,
          grandTotal: 500,
          itemCount: 2,
          lineCount: 1,
          status: 'completed',
          createdAt: paidAt,
          items: const [
            SaleItem(
              name: 'Paneer Tikka',
              quantity: 2,
              unitPrice: 225,
              lineTotal: 450,
              menuItemId: 'm1',
            ),
          ],
        ),
      );

      final snap = await service.load(
        rangePreset: QuickReportPreset.last7Days,
        now: DateTime(2026, 8, 2, 12),
      );
      expect(snap.insights, isNotEmpty);
      expect(
        snap.insights.any((i) => i.kind == InsightKind.topItems),
        isTrue,
      );
    });
  });
}
