/// Bridges legacy / short layout IDs to canonical Component Registry IDs.
///
/// DashboardConfiguration historically used snake_case ids (`kpi_row`).
/// The Component Registry uses dotted ids (`dashboard.revenue`).
/// Receipt sections use short names (`logo`, `gst`).
///
/// The Runtime Renderer owns this mapping so Studio never touches widgets.
abstract final class ComponentIdResolver {
  /// Canonical registry ID for [rawId], or [rawId] when already canonical /
  /// unknown (builders may still register custom IDs).
  static String canonicalize(String rawId) {
    final trimmed = rawId.trim();
    if (trimmed.isEmpty) return trimmed;
    return _aliases[trimmed] ?? trimmed;
  }

  /// Optional feature flag that gates [componentId].
  static String? featureKeyFor(String componentId) {
    final id = canonicalize(componentId);
    return _featureGates[id];
  }

  static const Map<String, String> _aliases = {
    // Dashboard — legacy layout → registry
    'kpi_row': 'dashboard.revenue',
    'floor_status': 'dashboard.floor',
    'kitchen_ops': 'dashboard.kitchen',
    'pending_bills': 'dashboard.pendingBills',
    // Receipt — section names → registry
    'logo': 'receipt.logo',
    'items': 'receipt.items',
    'tax': 'receipt.tax',
    'gst': 'receipt.tax',
    'footer': 'receipt.footer',
    // Receipt — extended blocks (registered by bootstrap)
    'header': 'receipt.header',
    'address': 'receipt.address',
    'totals': 'receipt.totals',
    'qr': 'receipt.qr',
    'payment': 'receipt.qr',
    'restaurantName': 'receipt.restaurantName',
    // Workflow — short step types → registry
    'start': 'workflow.start',
    'trigger': 'workflow.start',
    'end': 'workflow.end',
    'finish': 'workflow.end',
    'action': 'workflow.action',
    'condition': 'workflow.condition',
    'branch': 'workflow.condition',
    'notify': 'workflow.notify',
    'notification': 'workflow.notify',
    'quikot': 'workflow.quikotEvent',
    'quikot_event': 'workflow.quikotEvent',
    'quikot_bump': 'workflow.quikotBump',
    'quikot_alert': 'workflow.quikotAlert',
    'delay': 'workflow.delay',
    'wait': 'workflow.delay',
  };

  static const Map<String, String> _featureGates = {
    'counter.sales': 'salesModule',
    'counter.reports': 'reportsModule',
    'workflow.quikotEvent': 'quikotHardware',
    'workflow.quikotBump': 'quikotHardware',
    'workflow.quikotAlert': 'quikotHardware',
  };
}
