import 'package:flutter/material.dart';

import '../../data/menu_data.dart';
import '../../models/configuration/configuration_sections.dart';
import '../../models/printing/kitchen_print_job.dart';
import '../../models/printing/print_document.dart';
import '../../models/printing/print_history_entry.dart';
import '../../models/printing/printer_types.dart';
import '../../services/printing/print_history_service.dart';
import '../../services/printing/printer_management_service.dart';

/// Studio Printers — discovery stub, roles, defaults, test print.
///
/// Edits [PrinterPreferences] draft only; Studio Save persists via
/// USB / LAN / Classic Bluetooth deliver ESC/POS via production adapters.
class PrintersPanel extends StatefulWidget {
  const PrintersPanel({
    super.key,
    required this.value,
    required this.onChanged,
    this.kitchenStations = const [],
  });

  final PrinterPreferences value;
  final ValueChanged<PrinterPreferences> onChanged;

  /// Catalog from [WorkflowConfiguration.kitchenStations] for assignment.
  final List<KitchenStation> kitchenStations;

  @override
  State<PrintersPanel> createState() => _PrintersPanelState();
}

class _PrintersPanelState extends State<PrintersPanel> {
  final PrinterManagementService _management = PrinterManagementService.instance;

  @override
  void initState() {
    super.initState();
    _management.addListener(_onManagementChanged);
  }

  @override
  void dispose() {
    _management.removeListener(_onManagementChanged);
    super.dispose();
  }

  void _onManagementChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _discover() async {
    await _management.discover();
  }

  void _remember(DiscoveredPrinter device, {PrinterRole? role}) {
    widget.onChanged(
      widget.value.remember(device.toSaved(role: role)),
    );
  }

  void _remove(String id) {
    widget.onChanged(widget.value.remove(id));
  }

  void _setRole(SavedPrinter printer, PrinterRole role) {
    widget.onChanged(widget.value.assignRole(printer.id, role));
  }

  void _setDefault(PrinterRole role, String? id) {
    widget.onChanged(
      widget.value.setDefault(role: role, printerId: id),
    );
  }

  void _setStation(SavedPrinter printer, String? stationId) {
    final trimmed = stationId?.trim();
    widget.onChanged(
      widget.value.updateRouting(
        printer.id,
        stationId: trimmed,
        clearStationId: trimmed == null || trimmed.isEmpty,
      ),
    );
  }

  void _toggleCategory(SavedPrinter printer, String categoryId) {
    final next = List<String>.from(printer.categoryIds);
    if (next.contains(categoryId)) {
      next.remove(categoryId);
    } else {
      next.add(categoryId);
    }
    widget.onChanged(
      widget.value.updateRouting(printer.id, categoryIds: next),
    );
  }

  String? _stationLabel(String? stationId) {
    final key = stationId?.trim();
    if (key == null || key.isEmpty) return null;
    for (final station in widget.kitchenStations) {
      if (station.id == key) return station.label;
    }
    return key;
  }

  Future<void> _editStation(SavedPrinter printer) async {
    final stations = widget.kitchenStations;
    if (stations.isEmpty) {
      final controller = TextEditingController(text: printer.stationId ?? '');
      final next = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Kitchen station'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Station id',
              hintText: 'Configure stations in Workflow Builder',
              helperText:
                  'No workflow stations yet — enter a free-form id or add '
                  'stations under Workflow Builder first.',
            ),
            onSubmitted: (v) => Navigator.pop(context, v),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, ''),
              child: const Text('Clear'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: const Text('Save'),
            ),
          ],
        ),
      );
      controller.dispose();
      if (next == null) return;
      _setStation(printer, next);
      return;
    }

    final next = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Assign kitchen station'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, ''),
            child: const Text('Clear assignment'),
          ),
          for (final station in stations)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, station.id),
              child: Text(
                '${station.label} (${station.id})'
                '${printer.stationId == station.id ? ' · current' : ''}',
              ),
            ),
        ],
      ),
    );
    if (next == null) return;
    _setStation(printer, next);
  }

  Future<void> _testPrint(SavedPrinter printer) async {
    final result = await _management.testPrintAndDeliver(
      printerId: printer.id,
      displayName: printer.displayName,
      transport: printer.transport,
      jobKind: printer.role == PrinterRole.kitchen
          ? PrintJobKind.kot
          : PrintJobKind.receipt,
      charactersPerLine: printer.charactersPerLine,
      host: printer.host,
      port: printer.port,
      bluetoothAddress: printer.bluetoothAddress,
    );
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final deliveryNote = result.accepted
        ? '${printer.transport.label} accepted'
        : (result.delivery.message ?? 'rejected');
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Test print · ${result.byteCount} bytes · $deliveryNote',
        ),
        action: SnackBarAction(
          label: 'Preview',
          onPressed: () {
            showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                title: Text('Test · ${printer.displayName}'),
                content: SingleChildScrollView(
                  child: SelectableText(
                    result.encoded.textPreview,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Close'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _openDrawer(SavedPrinter printer) async {
    _management.ensureAdapterFor(printer);
    final result = await _management.openCashDrawer(printerId: printer.id);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          result.accepted
              ? (result.message ?? 'Cash drawer opened')
              : (result.message ?? 'Cash drawer failed'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prefs = widget.value;
    final colorScheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Text(
          'Printers',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          'Discover devices, assign receipt/kitchen roles, set defaults, and '
          'configure kitchen category/station routing and course tickets. '
          'Studio Save persists preferences.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 16),
        _CourseTicketsCard(
          prefs: prefs,
          onChanged: widget.onChanged,
        ),
        const SizedBox(height: 16),
        const _PrintHistoryCard(),
        const SizedBox(height: 20),
        Row(
          children: [
            FilledButton.tonalIcon(
              onPressed: _management.isDiscovering ? null : _discover,
              icon: _management.isDiscovering
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.radar, size: 18),
              label: Text(
                _management.isDiscovering ? 'Scanning…' : 'Discover',
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '${_management.discovered.length} found · '
              '${prefs.printers.length} saved',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          'Saved printers',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 8),
        if (prefs.printers.isEmpty)
          _EmptyHint(
            message:
                'No saved printers yet. Discover devices below and tap Add.',
          )
        else
          for (final printer in prefs.printers)
            _SavedPrinterTile(
              printer: printer,
              status: _management.statusOf(printer.id),
              supportsCashDrawer: _management
                  .ensureAdapterFor(printer)
                  .capabilities
                  .supportsCashDrawer,
              isDefaultReceipt:
                  prefs.defaultReceiptPrinterId == printer.id,
              isDefaultKitchen:
                  prefs.defaultKitchenPrinterId == printer.id,
              stationLabel: _stationLabel(printer.stationId),
              onRoleChanged: (role) => _setRole(printer, role),
              onMakeDefault: () => _setDefault(printer.role, printer.id),
              onClearDefault: () => _setDefault(printer.role, null),
              onEditStation: () => _editStation(printer),
              onToggleCategory: (categoryId) =>
                  _toggleCategory(printer, categoryId),
              onTestPrint: () => _testPrint(printer),
              onOpenDrawer: () => _openDrawer(printer),
              onRemove: () => _remove(printer.id),
            ),
        const SizedBox(height: 24),
        Text(
          'Discovered',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 8),
        if (_management.discovered.isEmpty)
          const _EmptyHint(
            message: 'Tap Discover to run the simulated scan.',
          )
        else
          for (final device in _management.discovered)
            _DiscoveredPrinterTile(
              device: device,
              alreadySaved: prefs.printerById(device.id) != null,
              onAddReceipt: () =>
                  _remember(device, role: PrinterRole.receipt),
              onAddKitchen: () =>
                  _remember(device, role: PrinterRole.kitchen),
            ),
        const SizedBox(height: 24),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Auto-discover on launch'),
          subtitle: const Text(
            'Reserved — stub discovery only; left off until transports exist.',
          ),
          value: prefs.autoDiscoverOnLaunch,
          onChanged: (v) => widget.onChanged(
            prefs.copyWith(autoDiscoverOnLaunch: v),
          ),
        ),
      ],
    );
  }
}

class _PrintHistoryCard extends StatefulWidget {
  const _PrintHistoryCard();

  @override
  State<_PrintHistoryCard> createState() => _PrintHistoryCardState();
}

class _PrintHistoryCardState extends State<_PrintHistoryCard> {
  final PrintHistoryService _history = PrintHistoryService.instance;
  final TextEditingController _query = TextEditingController();
  PrintJobKind? _kindFilter;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _history.addListener(_onChanged);
  }

  @override
  void dispose() {
    _history.removeListener(_onChanged);
    _query.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _reprint(PrintHistoryEntry entry) async {
    if (entry.kind != PrintJobKind.kot) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Receipt reprint needs live order + table from Billing. '
            'KOT reprint is available here.',
          ),
        ),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final reprinted = await _history.reprintKot(entry.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            reprinted.status == KitchenPrintJobStatus.printed
                ? 'Reprinted KOT · ${reprinted.byteCount ?? 0} bytes'
                : (reprinted.lastError ?? 'Reprint failed'),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reprint failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final results = _history.search(
      query: _query.text,
      kind: _kindFilter,
    );
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Print history',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Session log of kitchen, receipt, and test prints. Reprint rebuilds '
              'via existing builders — no stored ESC/POS payloads.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _query,
              decoration: const InputDecoration(
                labelText: 'Search',
                hintText: 'Order, table, printer, station…',
                prefixIcon: Icon(Icons.search, size: 20),
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                FilterChip(
                  label: const Text('All'),
                  selected: _kindFilter == null,
                  onSelected: (_) => setState(() => _kindFilter = null),
                ),
                FilterChip(
                  label: const Text('KOT'),
                  selected: _kindFilter == PrintJobKind.kot,
                  onSelected: (_) =>
                      setState(() => _kindFilter = PrintJobKind.kot),
                ),
                FilterChip(
                  label: const Text('Receipt'),
                  selected: _kindFilter == PrintJobKind.receipt,
                  onSelected: (_) =>
                      setState(() => _kindFilter = PrintJobKind.receipt),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (results.isEmpty)
              Text(
                'No matching prints yet.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else
              for (final entry in results.take(12))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(
                    '${entry.source.label} · ${entry.kind.name.toUpperCase()} '
                    '· ${entry.status.label}',
                  ),
                  subtitle: Text(
                    [
                      if (entry.orderId != null) '#${entry.orderId}',
                      if (entry.tableNumber != null) 'T${entry.tableNumber}',
                      entry.printerDisplayName ?? entry.printerId,
                      if (entry.courseLabel != null) entry.courseLabel,
                      if (entry.isReprint) 'reprint',
                    ].whereType<String>().join(' · '),
                  ),
                  trailing: entry.kind == PrintJobKind.kot && entry.canReprint
                      ? IconButton(
                          tooltip: 'Reprint',
                          onPressed: _busy ? null : () => _reprint(entry),
                          icon: const Icon(Icons.print_outlined),
                        )
                      : null,
                  onTap: entry.textPreview == null
                      ? null
                      : () {
                          showDialog<void>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: Text('Preview · ${entry.id}'),
                              content: SingleChildScrollView(
                                child: SelectableText(
                                  entry.textPreview!,
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: const Text('Close'),
                                ),
                              ],
                            ),
                          );
                        },
                ),
          ],
        ),
      ),
    );
  }
}

class _CourseTicketsCard extends StatelessWidget {
  const _CourseTicketsCard({
    required this.prefs,
    required this.onChanged,
  });

  final PrinterPreferences prefs;
  final ValueChanged<PrinterPreferences> onChanged;

  Future<void> _editCourse(
    BuildContext context, {
    KitchenCourse? existing,
  }) async {
    final idController = TextEditingController(text: existing?.id ?? '');
    final labelController = TextEditingController(text: existing?.label ?? '');
    var selectedCategories = List<String>.from(existing?.categoryIds ?? const []);
    final result = await showDialog<KitchenCourse>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(existing == null ? 'Add course' : 'Edit course'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: idController,
                  enabled: existing == null,
                  autofocus: existing == null,
                  decoration: const InputDecoration(
                    labelText: 'Course id',
                    hintText: 'e.g. main',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: labelController,
                  autofocus: existing != null,
                  decoration: const InputDecoration(
                    labelText: 'Label',
                    hintText: 'e.g. Main',
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Menu categories',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final category in MenuData.categories)
                      FilterChip(
                        label: Text(category.name),
                        selected: selectedCategories.contains(category.id),
                        onSelected: (selected) {
                          setLocal(() {
                            if (selected) {
                              selectedCategories = [
                                ...selectedCategories,
                                category.id,
                              ];
                            } else {
                              selectedCategories = [
                                for (final id in selectedCategories)
                                  if (id != category.id) id,
                              ];
                            }
                          });
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                context,
                KitchenCourse(
                  id: existing?.id ?? idController.text,
                  label: labelController.text,
                  sortOrder: existing?.sortOrder ?? prefs.kitchenCourses.length,
                  categoryIds: selectedCategories,
                ),
              ),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    idController.dispose();
    labelController.dispose();
    if (result == null) return;
    onChanged(prefs.upsertKitchenCourse(result));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Course-based kitchen tickets'),
              subtitle: const Text(
                'Uses the existing printer routing pipeline — split or group '
                'by course after category fan-out.',
              ),
              value: prefs.courseTicketsEnabled,
              onChanged: (v) {
                var next = prefs.copyWith(courseTicketsEnabled: v);
                if (v && next.kitchenCourses.isEmpty) {
                  next = next.copyWith(
                    kitchenCourses: KitchenCourse.defaultsCatalog(),
                  );
                }
                onChanged(next);
              },
            ),
            if (prefs.courseTicketsEnabled) ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Separate ticket per course'),
                subtitle: Text(
                  prefs.separateCourseTickets
                      ? 'One KOT job per course per kitchen printer'
                      : 'Single ticket with course section headers',
                ),
                value: prefs.separateCourseTickets,
                onChanged: (v) => onChanged(
                  prefs.copyWith(separateCourseTickets: v),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Courses',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => onChanged(
                      prefs.copyWith(
                        kitchenCourses: KitchenCourse.defaultsCatalog(),
                      ),
                    ),
                    child: const Text('Reset defaults'),
                  ),
                  IconButton(
                    tooltip: 'Add course',
                    onPressed: () => _editCourse(context),
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              if (prefs.kitchenCourses.isEmpty)
                Text(
                  'No courses configured.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final course in prefs.kitchenCourses)
                      InputChip(
                        label: Text(
                          '${course.label}'
                          '${course.categoryIds.isEmpty ? '' : ' · ${course.categoryIds.join(", ")}'}',
                        ),
                        onPressed: () =>
                            _editCourse(context, existing: course),
                        onDeleted: () =>
                            onChanged(prefs.removeKitchenCourse(course.id)),
                      ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      ),
    );
  }
}

class _SavedPrinterTile extends StatelessWidget {
  const _SavedPrinterTile({
    required this.printer,
    required this.status,
    required this.supportsCashDrawer,
    required this.isDefaultReceipt,
    required this.isDefaultKitchen,
    required this.stationLabel,
    required this.onRoleChanged,
    required this.onMakeDefault,
    required this.onClearDefault,
    required this.onEditStation,
    required this.onToggleCategory,
    required this.onTestPrint,
    required this.onOpenDrawer,
    required this.onRemove,
  });

  final SavedPrinter printer;
  final PrinterStatus status;
  final bool supportsCashDrawer;
  final bool isDefaultReceipt;
  final bool isDefaultKitchen;
  final String? stationLabel;
  final ValueChanged<PrinterRole> onRoleChanged;
  final VoidCallback onMakeDefault;
  final VoidCallback onClearDefault;
  final VoidCallback onEditStation;
  final ValueChanged<String> onToggleCategory;
  final VoidCallback onTestPrint;
  final VoidCallback onOpenDrawer;
  final VoidCallback onRemove;

  bool get _isDefault =>
      (printer.role == PrinterRole.receipt && isDefaultReceipt) ||
      (printer.role == PrinterRole.kitchen && isDefaultKitchen);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final station = stationLabel?.trim();
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.print_outlined, color: colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        printer.displayName,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      Text(
                        '${printer.transport.label} · ${status.label}'
                        '${_isDefault ? ' · Default ${printer.role.label}' : ''}'
                        '${station != null && station.isNotEmpty ? ' · $station' : ''}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Test print',
                  onPressed: onTestPrint,
                  icon: const Icon(Icons.playlist_add_check_outlined),
                ),
                if (supportsCashDrawer)
                  IconButton(
                    tooltip: 'Open cash drawer',
                    onPressed: onOpenDrawer,
                    icon: const Icon(Icons.point_of_sale_outlined),
                  ),
                IconButton(
                  tooltip: 'Remove',
                  onPressed: onRemove,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SegmentedButton<PrinterRole>(
                  segments: const [
                    ButtonSegment(
                      value: PrinterRole.receipt,
                      label: Text('Receipt'),
                      icon: Icon(Icons.receipt_long, size: 16),
                    ),
                    ButtonSegment(
                      value: PrinterRole.kitchen,
                      label: Text('Kitchen'),
                      icon: Icon(Icons.soup_kitchen_outlined, size: 16),
                    ),
                  ],
                  selected: {printer.role},
                  onSelectionChanged: (set) {
                    if (set.isEmpty) return;
                    onRoleChanged(set.first);
                  },
                ),
                if (_isDefault)
                  TextButton(
                    onPressed: onClearDefault,
                    child: const Text('Clear default'),
                  )
                else
                  TextButton(
                    onPressed: onMakeDefault,
                    child: Text('Set default ${printer.role.label}'),
                  ),
              ],
            ),
            if (printer.role == PrinterRole.kitchen) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      printer.isKitchenCatchAll
                          ? 'Routing: catch-all (unmatched categories)'
                          : 'Routing: ${printer.categoryIds.join(', ')}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: onEditStation,
                    icon: const Icon(Icons.place_outlined, size: 16),
                    label: Text(
                      station == null || station.isEmpty
                          ? 'Assign station'
                          : 'Station: $station',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final category in MenuData.categories)
                    FilterChip(
                      label: Text(category.name),
                      selected: printer.categoryIds.contains(category.id),
                      onSelected: (_) => onToggleCategory(category.id),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DiscoveredPrinterTile extends StatelessWidget {
  const _DiscoveredPrinterTile({
    required this.device,
    required this.alreadySaved,
    required this.onAddReceipt,
    required this.onAddKitchen,
  });

  final DiscoveredPrinter device;
  final bool alreadySaved;
  final VoidCallback onAddReceipt;
  final VoidCallback onAddKitchen;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        Icons.print,
        color: device.status == PrinterStatus.ready
            ? colorScheme.primary
            : colorScheme.outline,
      ),
      title: Text(device.displayName),
      subtitle: Text(
        '${device.transport.label} · ${device.status.label}'
        '${device.suggestedRole != null ? ' · suggests ${device.suggestedRole!.label}' : ''}',
      ),
      trailing: alreadySaved
          ? Text(
              'Saved',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: colorScheme.primary,
                  ),
            )
          : PopupMenuButton<PrinterRole>(
              tooltip: 'Add to saved printers',
              onSelected: (role) {
                if (role == PrinterRole.receipt) {
                  onAddReceipt();
                } else {
                  onAddKitchen();
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: PrinterRole.receipt,
                  child: Text('Add as Receipt'),
                ),
                PopupMenuItem(
                  value: PrinterRole.kitchen,
                  child: Text('Add as Kitchen'),
                ),
              ],
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text('Add'),
              ),
            ),
    );
  }
}
