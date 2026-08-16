import 'package:flutter/material.dart';

import '../../models/insights/insight.dart';
import '../../models/owner/owner_analytics_snapshot.dart';
import '../../utils/operations_snapshot.dart';
import '../../widgets/counter/dashboard/dashboard_kpi_row.dart';
import '../../widgets/counter/dashboard/dashboard_panel.dart';
import '../../widgets/counter/dashboard/kitchen_operations_panel.dart';
import '../../widgets/counter/dashboard/owner_analytics_panels.dart';
import '../../widgets/counter/dashboard/owner_insights_panel.dart';
import '../../widgets/counter/dashboard/pending_bills_summary.dart';
import '../../widgets/counter/dashboard/table_status_panel.dart';
import '../render_component.dart';
import '../render_context.dart';
import '../render_registry.dart';

/// Production dashboard builders — ops panels + owner analytics panels.
void registerDashboardBuilders(RenderRegistry registry) {
  // Operations (live floor — requires RenderContext.extra["operations"])
  registry.register('dashboard.revenue', _kpiBuilder);
  registry.register('dashboard.pendingBills', _pendingBillsBuilder);
  registry.register('dashboard.kitchen', _kitchenBuilder);
  registry.register('dashboard.floor', _floorBuilder);
  // Analytics (ledger — requires RenderContext.extra["ownerAnalytics"])
  registry.register('dashboard.sales', _salesBuilder);
  registry.register('dashboard.avgBill', _avgBillBuilder);
  registry.register('dashboard.transactions', _transactionsBuilder);
  registry.register('dashboard.paymentMethods', _paymentMethodsBuilder);
  registry.register('dashboard.activeTables', _activeTablesBuilder);
  // Insights (ledger heuristics — requires RenderContext.extra["aiInsights"])
  registry.register('dashboard.insights', _insightsBuilder);
}

OperationsSnapshot? _opsOrNull(RenderContext context) {
  final raw = context.extra['operations'];
  return raw is OperationsSnapshot ? raw : null;
}

OwnerAnalyticsSnapshot? _analyticsOrNull(RenderContext context) {
  final raw =
      context.extra['ownerAnalytics'] ?? context.extra['salesAnalytics'];
  return raw is OwnerAnalyticsSnapshot ? raw : null;
}

AiInsightsSnapshot? _insightsOrNull(RenderContext context) {
  final raw = context.extra['aiInsights'];
  return raw is AiInsightsSnapshot ? raw : null;
}

VoidCallback? _onOpenBilling(RenderContext context) {
  final raw = context.extra['onOpenBilling'];
  return raw is VoidCallback ? raw : null;
}

int _kpiColumns(RenderContext context) {
  final w = context.screenSize.width;
  if (w >= 1200) return 4;
  if (w >= 900) return 2;
  return 1;
}

/// Studio title override from layout props, when present.
String? _titleOverride(RenderComponent component) {
  final raw = component.props['titleOverride']?.toString().trim();
  if (raw == null || raw.isEmpty) return null;
  return raw;
}

Widget _unavailable(String title, String message) {
  return DashboardPanel(
    title: title,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Text(message),
    ),
  );
}

Widget _kpiBuilder(RenderContext context, RenderComponent component) {
  final ops = _opsOrNull(context);
  if (ops == null) {
    return _unavailable(
      _titleOverride(component) ?? 'Operations KPI',
      'Live operations unavailable on this surface.',
    );
  }
  final row = DashboardKpiRow(
    snapshot: ops,
    columns: _kpiColumns(context),
    onOpenBilling: _onOpenBilling(context),
    orderLabel: context.entity('order'),
    tableLabel: context.entity('table'),
    billLabel: context.entity('bill'),
  );
  final title = _titleOverride(component);
  if (title == null) return row;
  return DashboardPanel(title: title, child: row);
}

Widget _pendingBillsBuilder(RenderContext context, RenderComponent component) {
  final ops = _opsOrNull(context);
  if (ops == null) {
    return _unavailable(
      _titleOverride(component) ?? 'Pending Bills',
      'Live billing queue unavailable on this surface.',
    );
  }
  final bill = context.entity('bill');
  return PendingBillsSummary(
    pendingCount: ops.pendingBills,
    pendingAmount: ops.pendingAmount,
    oldestTable: ops.oldestBillingTable,
    onOpenBilling: _onOpenBilling(context),
    title: _titleOverride(component) ?? 'Pending ${bill}s',
    tableLabel: context.entity('table'),
  );
}

Widget _kitchenBuilder(RenderContext context, RenderComponent component) {
  final ops = _opsOrNull(context);
  if (ops == null) {
    return _unavailable(
      _titleOverride(component) ?? context.entity('kitchen'),
      'Kitchen queue unavailable on this surface.',
    );
  }
  return KitchenOperationsPanel(
    newCount: ops.kitchenNew,
    preparingCount: ops.kitchenPreparing,
    readyCount: ops.kitchenReady,
    longestWait: ops.longestKitchenWait,
    title: _titleOverride(component) ?? context.entity('kitchen'),
  );
}

Widget _floorBuilder(RenderContext context, RenderComponent component) {
  final ops = _opsOrNull(context);
  if (ops == null) {
    return _unavailable(
      _titleOverride(component) ?? 'Restaurant Floor',
      'Floor status unavailable on this surface.',
    );
  }
  return TableStatusPanel(
    statusCounts: ops.statusCounts,
    totalTables: ops.totalTables,
    activeTables: ops.activeTables,
    title: _titleOverride(component) ?? 'Restaurant Floor',
  );
}

Widget _salesBuilder(RenderContext context, RenderComponent component) {
  final analytics = _analyticsOrNull(context);
  if (analytics == null) {
    return _unavailable(
      _titleOverride(component) ?? 'Sales',
      'Sales analytics unavailable on this surface.',
    );
  }
  final row = OwnerSalesKpiRow(
    analytics: analytics,
    columns: _kpiColumns(context),
  );
  final title = _titleOverride(component);
  if (title == null) return row;
  return DashboardPanel(title: title, child: row);
}

Widget _avgBillBuilder(RenderContext context, RenderComponent component) {
  final analytics = _analyticsOrNull(context);
  if (analytics == null) {
    return _unavailable(
      _titleOverride(component) ?? 'Average Bill',
      'Sales analytics unavailable on this surface.',
    );
  }
  return OwnerAvgBillPanel(
    analytics: analytics,
    title: _titleOverride(component) ?? 'Average Bill',
  );
}

Widget _transactionsBuilder(RenderContext context, RenderComponent component) {
  final analytics = _analyticsOrNull(context);
  if (analytics == null) {
    return _unavailable(
      _titleOverride(component) ?? 'Transactions',
      'Sales analytics unavailable on this surface.',
    );
  }
  return OwnerTransactionsPanel(
    analytics: analytics,
    title: _titleOverride(component) ?? 'Transactions',
  );
}

Widget _paymentMethodsBuilder(
  RenderContext context,
  RenderComponent component,
) {
  final analytics = _analyticsOrNull(context);
  if (analytics == null) {
    return _unavailable(
      _titleOverride(component) ?? 'Payment Methods',
      'Sales analytics unavailable on this surface.',
    );
  }
  return OwnerPaymentMethodsPanel(
    analytics: analytics,
    title: _titleOverride(component) ?? 'Payment Methods',
  );
}

/// Prefers live ops count; falls back to a ledger-only placeholder.
Widget _activeTablesBuilder(RenderContext context, RenderComponent component) {
  final ops = _opsOrNull(context);
  final title = _titleOverride(component) ?? 'Active Tables';
  if (ops != null) {
    return DashboardPanel(
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${ops.activeTables}',
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
          ),
          Text('of ${ops.totalTables} total'),
        ],
      ),
    );
  }
  return _unavailable(title, 'Live table count unavailable on this surface.');
}

Widget _insightsBuilder(RenderContext context, RenderComponent component) {
  final snapshot = _insightsOrNull(context);
  final title = _titleOverride(component) ?? 'AI Insights';
  if (snapshot == null) {
    return _unavailable(
      title,
      'Insights unavailable. Enable AI Insights or refresh analytics.',
    );
  }
  return OwnerInsightsPanel(snapshot: snapshot, title: title);
}
