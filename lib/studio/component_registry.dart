/// Lightweight component ID registry for Studio builders.
///
/// Studio modules (Dashboard / Receipt / Workflow / Waiter / Counter) manipulate
/// these IDs rather than Flutter widgets directly.
///
/// Widget mapping lives in the Runtime Render Engine (`lib/runtime/`) —
/// [ComponentRegistry] is the ID catalog only; builders register against
/// these IDs via [RenderRegistry]. Builder palettes only offer IDs that have
/// a registered Runtime builder when one exists.
class StudioComponentDescriptor {
  const StudioComponentDescriptor({
    required this.id,
    required this.category,
    required this.label,
    this.description,
    this.group,
  });

  final String id;
  final String category;
  final String label;
  final String? description;

  /// Palette subsection within [category] (e.g. Operations / Analytics).
  /// Falls back to a title-cased [category] when unset.
  final String? group;

  String get groupLabel {
    final explicit = group?.trim();
    if (explicit != null && explicit.isNotEmpty) return explicit;
    if (category.isEmpty) return 'Other';
    return '${category[0].toUpperCase()}${category.substring(1)}';
  }
}

/// Extensible catalog of known Studio component IDs.
class ComponentRegistry {
  ComponentRegistry._();

  static final List<StudioComponentDescriptor> _components = [
    const StudioComponentDescriptor(
      id: 'dashboard.revenue',
      category: 'dashboard',
      group: 'Operations',
      label: 'Revenue KPI',
      description: 'Today revenue and KPI strip',
    ),
    const StudioComponentDescriptor(
      id: 'dashboard.pendingBills',
      category: 'dashboard',
      group: 'Operations',
      label: 'Pending Bills',
      description: 'Tables waiting for payment',
    ),
    const StudioComponentDescriptor(
      id: 'dashboard.kitchen',
      category: 'dashboard',
      group: 'Operations',
      label: 'Kitchen Operations',
      description: 'Kitchen ticket queue snapshot',
    ),
    const StudioComponentDescriptor(
      id: 'dashboard.floor',
      category: 'dashboard',
      group: 'Operations',
      label: 'Floor Status',
      description: 'Table occupancy by status',
    ),
    // Analytics IDs — Runtime builders registered for the owner dashboard.
    const StudioComponentDescriptor(
      id: 'dashboard.sales',
      category: 'dashboard',
      group: 'Analytics',
      label: 'Sales KPI',
      description: 'Sales totals overview (ledger)',
    ),
    const StudioComponentDescriptor(
      id: 'dashboard.avgBill',
      category: 'dashboard',
      group: 'Analytics',
      label: 'Average Bill',
      description: 'Average ticket value (ledger)',
    ),
    const StudioComponentDescriptor(
      id: 'dashboard.activeTables',
      category: 'dashboard',
      group: 'Analytics',
      label: 'Active Tables',
      description: 'Occupied table count (live ops when available)',
    ),
    const StudioComponentDescriptor(
      id: 'dashboard.transactions',
      category: 'dashboard',
      group: 'Analytics',
      label: 'Transactions',
      description: 'Recent transaction volume (ledger)',
    ),
    const StudioComponentDescriptor(
      id: 'dashboard.paymentMethods',
      category: 'dashboard',
      group: 'Analytics',
      label: 'Payment Methods',
      description: 'Payment mix breakdown (ledger)',
    ),
    const StudioComponentDescriptor(
      id: 'dashboard.insights',
      category: 'dashboard',
      group: 'Analytics',
      label: 'AI Insights',
      description: 'Rule-based insights from ledger analytics',
    ),
    const StudioComponentDescriptor(
      id: 'receipt.logo',
      category: 'receipt',
      label: 'Logo',
    ),
    const StudioComponentDescriptor(
      id: 'receipt.restaurantName',
      category: 'receipt',
      label: 'Restaurant Name',
    ),
    const StudioComponentDescriptor(
      id: 'receipt.header',
      category: 'receipt',
      label: 'Header',
    ),
    const StudioComponentDescriptor(
      id: 'receipt.address',
      category: 'receipt',
      label: 'Address',
    ),
    const StudioComponentDescriptor(
      id: 'receipt.items',
      category: 'receipt',
      label: 'Line Items',
    ),
    const StudioComponentDescriptor(
      id: 'receipt.totals',
      category: 'receipt',
      label: 'Totals',
    ),
    const StudioComponentDescriptor(
      id: 'receipt.tax',
      category: 'receipt',
      label: 'Tax Block',
    ),
    const StudioComponentDescriptor(
      id: 'receipt.qr',
      category: 'receipt',
      label: 'Payment Block',
      description: 'UPI / payment URI or uploaded QR on the receipt',
    ),
    const StudioComponentDescriptor(
      id: 'receipt.footer',
      category: 'receipt',
      label: 'Footer',
    ),
    // Workflow node IDs — catalog only until Workflow Builder / Runtime handlers.
    const StudioComponentDescriptor(
      id: 'workflow.start',
      category: 'workflow',
      group: 'Flow',
      label: 'Start',
      description: 'Workflow entry trigger',
    ),
    const StudioComponentDescriptor(
      id: 'workflow.end',
      category: 'workflow',
      group: 'Flow',
      label: 'End',
      description: 'Workflow terminal node',
    ),
    const StudioComponentDescriptor(
      id: 'workflow.action',
      category: 'workflow',
      group: 'Actions',
      label: 'Action',
      description: 'Generic workflow action',
    ),
    const StudioComponentDescriptor(
      id: 'workflow.condition',
      category: 'workflow',
      group: 'Flow',
      label: 'Condition',
      description: 'Branch on a condition',
    ),
    const StudioComponentDescriptor(
      id: 'workflow.notify',
      category: 'workflow',
      group: 'Actions',
      label: 'Notify',
      description: 'Send a notification or alert',
    ),
    const StudioComponentDescriptor(
      id: 'workflow.quikotEvent',
      category: 'workflow',
      group: 'Hardware',
      label: 'QuiKOT Event',
      description: 'React to a QuiKOT device event (simulated ESP32)',
    ),
    const StudioComponentDescriptor(
      id: 'workflow.quikotBump',
      category: 'workflow',
      group: 'Hardware',
      label: 'QuiKOT Bump',
      description: 'Kitchen bump / acknowledge from QuiKOT',
    ),
    const StudioComponentDescriptor(
      id: 'workflow.quikotAlert',
      category: 'workflow',
      group: 'Hardware',
      label: 'QuiKOT Alert',
      description: 'Manager / panic alert from QuiKOT',
    ),
    const StudioComponentDescriptor(
      id: 'workflow.delay',
      category: 'workflow',
      group: 'Flow',
      label: 'Delay',
      description: 'Wait before continuing',
    ),
    const StudioComponentDescriptor(
      id: 'waiter.quickBill',
      category: 'waiter',
      label: 'Quick Bill',
    ),
    const StudioComponentDescriptor(
      id: 'waiter.tableGrid',
      category: 'waiter',
      label: 'Table Grid',
    ),
    const StudioComponentDescriptor(
      id: 'counter.sales',
      category: 'counter',
      label: 'Sales Module',
    ),
    const StudioComponentDescriptor(
      id: 'counter.reports',
      category: 'counter',
      label: 'Reports Module',
    ),
  ];

  static List<StudioComponentDescriptor> get all =>
      List.unmodifiable(_components);

  static List<StudioComponentDescriptor> byCategory(String category) =>
      _components.where((c) => c.category == category).toList();

  static StudioComponentDescriptor? find(String id) {
    for (final c in _components) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Additional component IDs can be registered at runtime for Studio modules.
  static void register(StudioComponentDescriptor descriptor) {
    _components.removeWhere((c) => c.id == descriptor.id);
    _components.add(descriptor);
  }
}
