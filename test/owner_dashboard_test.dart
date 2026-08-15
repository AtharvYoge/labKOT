import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/models/configuration/configuration_snapshot.dart';
import 'package:restaurant_pos/models/owner/owner_analytics_snapshot.dart';
import 'package:restaurant_pos/models/reports/sales_report.dart';
import 'package:restaurant_pos/models/sale.dart';
import 'package:restaurant_pos/models/sale_item.dart';
import 'package:restaurant_pos/models/sales/sales_analytics.dart';
import 'package:restaurant_pos/runtime/runtime.dart';
import 'package:restaurant_pos/services/configuration/configuration_service.dart';
import 'package:restaurant_pos/services/database/database_service.dart';
import 'package:restaurant_pos/services/database/sale_repository.dart';
import 'package:restaurant_pos/services/order_service.dart';
import 'package:restaurant_pos/services/owner/owner_analytics_service.dart';
import 'package:restaurant_pos/widgets/counter/dashboard/owner_analytics_panels.dart';

import 'support/test_database.dart';

OwnerAnalyticsSnapshot _sampleAnalytics() {
  return OwnerAnalyticsSnapshot(
    asOf: DateTime(2026, 8, 6, 12),
    today: const DailySalesSummary(
      paidDate: '2026-08-06',
      revenue: 1500,
      subtotal: 1425,
      taxCollected: 75,
      orderCount: 3,
      averageBill: 500,
      highestBill: 700,
      lowestBill: 300,
    ),
    range: const RangeSalesSummary(
      fromDate: '2026-07-31',
      toDate: '2026-08-06',
      revenue: 4200,
      subtotal: 4000,
      taxCollected: 200,
      orderCount: 10,
      averageBill: 420,
    ),
    paymentBreakdown: const [
      PaymentBreakdownRow(
        method: 'cash',
        revenue: 2500,
        transactionCount: 6,
        percentage: 59.5,
      ),
      PaymentBreakdownRow(
        method: 'upi',
        revenue: 1700,
        transactionCount: 4,
        percentage: 40.5,
      ),
    ],
    recentTransactionCount: 10,
    presetLabel: 'Last 7 Days',
    locationId: 'default',
  );
}

RenderContext _ownerCtx(ConfigurationSnapshot snapshot) {
  return RenderContext(
    snapshot: snapshot,
    screenSize: const Size(1280, 800),
    platform: TargetPlatform.macOS,
    extra: {'ownerAnalytics': _sampleAnalytics()},
  );
}

void main() {
  setUp(() {
    RuntimeBootstrap.resetForTesting();
  });

  group('Owner analytics models', () {
    test('OwnerAnalyticsSnapshot JSON round-trip', () {
      final original = _sampleAnalytics();
      final restored = OwnerAnalyticsSnapshot.fromJson(original.toJson());
      expect(restored.today.revenue, 1500);
      expect(restored.range.orderCount, 10);
      expect(restored.paymentBreakdown, hasLength(2));
      expect(restored.presetLabel, 'Last 7 Days');
      expect(restored.locationId, 'default');
    });

    test('ownerDashboard feature flag defaults off', () {
      final features = ConfigurationSnapshot.defaults().features;
      expect(features.flags.containsKey('ownerDashboard'), isTrue);
      expect(features.isEnabled('ownerDashboard'), isFalse);
    });

    test('ownerSurface uses ownerDefaults without mutating ops layout', () {
      final ops = DashboardConfiguration.defaults();
      expect(
        ops.layout.any((c) => c.componentId == 'dashboard.revenue'),
        isTrue,
      );
      final owner = ops.ownerSurface;
      expect(
        owner.layout.map((c) => c.componentId),
        containsAll([
          'dashboard.sales',
          'dashboard.avgBill',
          'dashboard.transactions',
          'dashboard.paymentMethods',
        ]),
      );
      expect(
        owner.layout.any((c) => c.componentId == 'dashboard.kitchen'),
        isFalse,
      );
      // Ops layout unchanged
      expect(
        ops.layout.any((c) => c.componentId == 'dashboard.revenue'),
        isTrue,
      );
    });
  });

  group('Owner dashboard Runtime builders', () {
    test('analytics builders render with ownerAnalytics extra', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      final snapshot = ConfigurationSnapshot.defaults();
      final ctx = _ownerCtx(snapshot);
      final owner = DashboardConfiguration.ownerDefaults();
      final widgets = engine.dashboard.build(ctx, owner);
      expect(widgets, isNotEmpty);

      final sales = engine.renderer.renderComponent(
        ctx,
        RenderComponent(id: 'dashboard.sales'),
      );
      expect(sales, isA<OwnerSalesKpiRow>());
    });

    test('analytics builders degrade without ownerAnalytics', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      final ctx = RenderContext(
        snapshot: ConfigurationSnapshot.defaults(),
        screenSize: const Size(800, 600),
        platform: TargetPlatform.macOS,
        extra: const {},
      );
      final sales = engine.renderer.renderComponent(
        ctx,
        RenderComponent(id: 'dashboard.sales'),
      );
      expect(sales, isNotNull);
      expect(sales, isNot(isA<OwnerSalesKpiRow>()));
    });

    test('ops builders degrade without operations on owner surface', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      final ctx = _ownerCtx(ConfigurationSnapshot.defaults());
      final kitchen = engine.renderer.renderComponent(
        ctx,
        RenderComponent(id: 'dashboard.kitchen'),
      );
      expect(kitchen, isNotNull);
    });
  });

  group('OwnerAnalyticsService + SaleRepository', () {
    setUpAll(configureTestDatabase);

    setUp(() async {
      await resetTestDatabase();
      final service =
          OrderService.local(enablePolling: false, resetOnStart: true);
      await service.initialized;
      service.dispose();
      ConfigurationService.resetInstanceForTesting();
      await ConfigurationService.instance.initialize(isOwner: true);
    });

    tearDown(() {
      ConfigurationService.resetInstanceForTesting();
    });

    test('load aggregates ledger sales without OrderService', () async {
      final repo = SaleRepository();
      await repo.insertSale(
        Sale(
          saleId: 'owner-sale-1',
          orderId: 'ord-1',
          tableNumber: 3,
          paidAt: DateTime.now(),
          paidDate: Sale.formatPaidDate(DateTime.now()),
          paymentMethod: 'cash',
          subtotal: 100,
          taxAmount: 5,
          taxRate: 0.05,
          grandTotal: 105,
          itemCount: 1,
          lineCount: 1,
          items: const [
            SaleItem(
              name: 'Tea',
              quantity: 1,
              unitPrice: 100,
              lineTotal: 100,
            ),
          ],
        ),
      );

      final analytics = await OwnerAnalyticsService(saleRepository: repo).load(
        rangePreset: QuickReportPreset.todayClosing,
      );
      expect(analytics.today.orderCount, 1);
      expect(analytics.today.revenue, 105);
      expect(analytics.recentTransactionCount, 1);
      expect(DatabaseService.dbVersion, greaterThanOrEqualTo(6));
    });
  });
}
