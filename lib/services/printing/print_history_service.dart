import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/billing/payment_method.dart';
import '../../models/configuration/configuration_sections.dart';
import '../../models/order_model.dart';
import '../../models/order_status.dart';
import '../../models/printing/kitchen_print_job.dart';
import '../../models/printing/print_document.dart';
import '../../models/printing/print_history_entry.dart';
import '../../models/printing/printer_types.dart';
import '../../models/restaurant_table.dart';
import '../billing/printer_service.dart';
import '../configuration/configuration_service.dart';
import '../database/print_job_repository.dart';
import 'esc_pos_cash_drawer.dart';
import 'esc_pos_encoder.dart';
import 'kitchen_print_document_builder.dart';
import 'printer_management_service.dart';

/// Searchable print history with reprint support (SQLite-backed).
///
/// Records kitchen jobs, receipt deliveries, and test prints. Reprint always
/// rebuilds via [KitchenPrintDocumentBuilder] / [PrinterService] and delivers
/// through [PrinterManagementService.deliverEscPos] — no second layout engine.
class PrintHistoryService extends ChangeNotifier {
  PrintHistoryService({
    PrinterManagementService? management,
    ConfigurationService? configuration,
    PrinterService? receiptPrinter,
    EscPosEncoder? encoder,
    PrintJobRepository? store,
    this.maxEntries = 200,
  }) : _managementOverride = management,
       _configuration = configuration ?? ConfigurationService.instance,
       _receiptPrinter = receiptPrinter ?? PrinterService(),
       _encoder = encoder ?? EscPosEncoder(),
       _store = store ?? PrintJobRepository();

  static final PrintHistoryService instance = PrintHistoryService();

  final PrinterManagementService? _managementOverride;
  final ConfigurationService _configuration;
  final PrinterService _receiptPrinter;
  final EscPosEncoder _encoder;
  final PrintJobRepository _store;
  final int maxEntries;

  PrinterManagementService get _management =>
      _managementOverride ?? PrinterManagementService.instance;

  final List<PrintHistoryEntry> _entries = [];

  List<PrintHistoryEntry> get entries => List.unmodifiable(_entries);

  /// Upserts a kitchen job snapshot (same [KitchenPrintJob.id]).
  void recordKitchenJob(KitchenPrintJob job, {String? printerDisplayName}) {
    final display =
        printerDisplayName ??
        _configuration.printers.printerById(job.printerId ?? '')?.displayName;
    final index = _entries.indexWhere((e) => e.id == job.id);
    if (index >= 0) {
      _entries[index].applyKitchenJob(job, printerDisplayName: display);
    } else {
      _entries.insert(
        0,
        PrintHistoryEntry.fromKitchenJob(job, printerDisplayName: display),
      );
      _trim();
    }
    notifyListeners();
    unawaited(_persistEntry(_entries.firstWhere((e) => e.id == job.id)));
  }

  /// Records a receipt delivery after [PrinterService.buildEscPosBytes] + deliver.
  PrintHistoryEntry recordReceipt({
    required String orderId,
    required int tableNumber,
    required String printerId,
    required PaymentMethod paymentMethod,
    required String textPreview,
    required int byteCount,
    required bool accepted,
    double? gstRate,
    String? printerDisplayName,
    String? lastError,
    String? reprintedFromId,
    ReceiptCopyKind? copyKind,
  }) {
    final entry = PrintHistoryEntry(
      id: PrintHistoryEntry.nextId('rcp'),
      kind: PrintJobKind.receipt,
      source: PrintHistorySource.receipt,
      status: accepted
          ? KitchenPrintJobStatus.printed
          : KitchenPrintJobStatus.failed,
      createdAt: DateTime.now(),
      completedAt: DateTime.now(),
      orderId: orderId,
      tableNumber: tableNumber,
      printerId: printerId,
      printerDisplayName:
          printerDisplayName ??
          _configuration.printers.printerById(printerId)?.displayName,
      textPreview: textPreview,
      byteCount: byteCount,
      lastError: lastError,
      attempts: 1,
      paymentMethod: paymentMethod,
      gstRate: gstRate ?? _configuration.restaurant.taxRate,
      copyKind: copyKind,
      isReprint: reprintedFromId != null,
      reprintedFromId: reprintedFromId,
    );
    _entries.insert(0, entry);
    _trim();
    notifyListeners();
    unawaited(_persistEntry(entry));
    return entry;
  }

  /// Records a Studio / management test print delivery.
  PrintHistoryEntry recordTestPrint({
    required TestPrintResult encoded,
    required bool accepted,
    String? lastError,
  }) {
    final entry = PrintHistoryEntry(
      id: PrintHistoryEntry.nextId('tst'),
      kind: encoded.jobKind,
      source: PrintHistorySource.test,
      status: accepted
          ? KitchenPrintJobStatus.printed
          : KitchenPrintJobStatus.failed,
      createdAt: DateTime.now(),
      completedAt: DateTime.now(),
      printerId: encoded.printerId,
      printerDisplayName: encoded.displayName,
      textPreview: encoded.textPreview,
      byteCount: encoded.byteCount,
      lastError: lastError,
      attempts: 1,
      charactersPerLine: null,
    );
    _entries.insert(0, entry);
    _trim();
    notifyListeners();
    unawaited(_persistEntry(entry));
    return entry;
  }

  PrintHistoryEntry? entryById(String id) {
    for (final entry in _entries) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  /// Filter history for Studio / counter search.
  List<PrintHistoryEntry> search({
    String? query,
    String? orderId,
    int? tableNumber,
    String? printerId,
    KitchenPrintJobStatus? status,
    PrintJobKind? kind,
    PrintHistorySource? source,
    DateTime? from,
    DateTime? to,
  }) {
    final q = query?.trim().toLowerCase();
    return [
      for (final entry in _entries)
        if (_matches(
          entry,
          query: q,
          orderId: orderId,
          tableNumber: tableNumber,
          printerId: printerId,
          status: status,
          kind: kind,
          source: source,
          from: from,
          to: to,
        ))
          entry,
    ];
  }

  bool _matches(
    PrintHistoryEntry entry, {
    required String? query,
    required String? orderId,
    required int? tableNumber,
    required String? printerId,
    required KitchenPrintJobStatus? status,
    required PrintJobKind? kind,
    required PrintHistorySource? source,
    required DateTime? from,
    required DateTime? to,
  }) {
    if (orderId != null && entry.orderId != orderId) return false;
    if (tableNumber != null && entry.tableNumber != tableNumber) return false;
    if (printerId != null && entry.printerId != printerId) return false;
    if (status != null && entry.status != status) return false;
    if (kind != null && entry.kind != kind) return false;
    if (source != null && entry.source != source) return false;
    if (from != null && entry.createdAt.isBefore(from)) return false;
    if (to != null && entry.createdAt.isAfter(to)) return false;
    if (query != null && query.isNotEmpty) {
      final haystack = [
        entry.orderId,
        entry.tableNumber?.toString(),
        entry.printerId,
        entry.printerDisplayName,
        entry.stationId,
        entry.courseLabel,
        entry.courseId,
        entry.ticketKind.headerLabel,
        entry.reason,
        entry.copyKind?.label,
        entry.textPreview,
        entry.source.label,
        entry.kind.name,
        entry.status.label,
        entry.lastError,
      ].whereType<String>().join(' ').toLowerCase();
      if (!haystack.contains(query)) return false;
    }
    return true;
  }

  /// Rebuilds a KOT via [KitchenPrintDocumentBuilder] and re-delivers bytes.
  Future<PrintHistoryEntry> reprintKot(
    String historyId, {
    OrderModel? order,
    String? printerIdOverride,
  }) async {
    final source = entryById(historyId);
    if (source == null) {
      throw StateError('Print history entry "$historyId" not found');
    }
    if (source.kind != PrintJobKind.kot) {
      throw StateError('Entry "$historyId" is not a kitchen ticket');
    }
    if (!source.canReprint) {
      throw StateError('Entry "$historyId" is not reprintable yet');
    }

    final printerId =
        printerIdOverride ??
        source.printerId ??
        _configuration.printers.defaultIdFor(PrinterRole.kitchen);
    if (printerId == null || printerId.isEmpty) {
      throw StateError('No kitchen printer configured for reprint');
    }
    final saved = _configuration.printers.printerById(printerId);
    if (saved == null) {
      throw StateError('Kitchen printer "$printerId" is not in preferences');
    }

    final items = source.itemsSnapshot;
    if (items == null || items.isEmpty) {
      if (order == null || order.items.isEmpty) {
        throw StateError('No item snapshot available to reprint KOT');
      }
    }
    final printOrder = OrderModel(
      orderId: source.orderId ?? order?.orderId ?? 'reprint',
      tableNumber: source.tableNumber ?? order?.tableNumber ?? 0,
      items: items ?? order!.items,
      timestamp: order?.timestamp ?? source.createdAt,
      notes: order?.notes,
      orderStatus: order?.orderStatus ?? OrderStatus.newOrder,
    );

    final stationLabel = _configuration.workflow.stationDisplayLabel(
      source.stationId,
    );
    final prefs = _configuration.printers;
    final groupOnTicket =
        prefs.courseTicketsEnabled &&
        !prefs.separateCourseTickets &&
        prefs.kitchenCourses.isNotEmpty &&
        (source.courseId == null || source.courseId!.isEmpty);

    // Same KOT builder path as KitchenPrintService._printJob — no alternate formatter.
    final builder = KitchenPrintDocumentBuilder(
      charactersPerLine: saved.charactersPerLine,
    );
    final text = builder.buildText(
      printOrder,
      ticketKind: source.ticketKind,
      stationId: stationLabel,
      courseLabel: source.courseLabel,
      reason: source.reason,
      groupByCourses: groupOnTicket,
      courses: prefs.kitchenCourses,
      resolveCourse: prefs.courseTicketsEnabled
          ? prefs.resolveCourseForItem
          : null,
    );
    final bytes = _encoder.encode(
      builder.buildDocument(
        printOrder,
        ticketKind: source.ticketKind,
        stationId: stationLabel,
        courseLabel: source.courseLabel,
        reason: source.reason,
        groupByCourses: groupOnTicket,
        courses: prefs.kitchenCourses,
        resolveCourse: prefs.courseTicketsEnabled
            ? prefs.resolveCourseForItem
            : null,
      ),
    );

    _management.ensureAdapterFor(saved);
    final delivery = await _management.deliverEscPos(
      printerId: printerId,
      bytes: bytes,
    );

    final entry = PrintHistoryEntry(
      id: PrintHistoryEntry.nextId('kot-rp'),
      kind: PrintJobKind.kot,
      source: PrintHistorySource.kitchenJob,
      status: delivery.accepted
          ? KitchenPrintJobStatus.printed
          : KitchenPrintJobStatus.failed,
      createdAt: DateTime.now(),
      completedAt: DateTime.now(),
      orderId: printOrder.orderId,
      tableNumber: printOrder.tableNumber,
      printerId: printerId,
      printerDisplayName: saved.displayName,
      stationId: source.stationId,
      courseId: source.courseId,
      courseLabel: source.courseLabel,
      ticketKind: source.ticketKind,
      reason: source.reason,
      textPreview: text,
      byteCount: bytes.length,
      lastError: delivery.accepted ? null : delivery.message,
      attempts: 1,
      itemsSnapshot: List.of(printOrder.items),
      charactersPerLine: saved.charactersPerLine,
      isReprint: true,
      reprintedFromId: source.id,
    );
    _entries.insert(0, entry);
    _trim();
    notifyListeners();
    unawaited(_persistEntry(entry));
    return entry;
  }

  /// Rebuilds a receipt via [PrinterService] and re-delivers bytes.
  Future<PrintHistoryEntry> reprintReceipt(
    String historyId, {
    required RestaurantTable table,
    required OrderModel order,
    PaymentMethod? paymentMethod,
    double? gstRate,
    String? printerIdOverride,
  }) async {
    final source = entryById(historyId);
    if (source == null) {
      throw StateError('Print history entry "$historyId" not found');
    }
    if (source.kind != PrintJobKind.receipt) {
      throw StateError('Entry "$historyId" is not a receipt');
    }

    final profile = source.copyKind == null
        ? null
        : _configuration.receipt.profileFor(source.copyKind!) ??
              _fallbackProfile(source.copyKind!);
    final targetRole = profile?.targetPrinterRole ?? PrinterRole.receipt;
    final printerId =
        printerIdOverride ??
        source.printerId ??
        profile?.printerId ??
        _configuration.printers.defaultIdFor(targetRole);
    if (printerId == null || printerId.isEmpty) {
      throw StateError('No receipt printer configured for reprint');
    }
    final saved = _configuration.printers.printerById(printerId);
    if (saved == null) {
      throw StateError('Receipt printer "$printerId" is not in preferences');
    }

    final method = paymentMethod ?? source.paymentMethod ?? PaymentMethod.cash;
    final rate = gstRate ?? source.gstRate ?? _configuration.restaurant.taxRate;

    _management.ensureAdapterFor(saved);
    final caps = _management.capabilitiesOf(printerId);
    final text = _receiptPrinter.buildReceipt(
      table: table,
      order: order,
      paymentMethod: method,
      gstRate: rate,
      profile: profile,
    );
    final bytes = _receiptPrinter.buildEscPosBytes(
      table: table,
      order: order,
      paymentMethod: method,
      gstRate: rate,
      capabilities: caps,
      profile: profile,
    );
    final delivery = await _management.deliverEscPos(
      printerId: printerId,
      bytes: bytes,
    );

    return recordReceipt(
      orderId: order.orderId,
      tableNumber: table.number,
      printerId: printerId,
      paymentMethod: method,
      textPreview: text,
      byteCount: bytes.length,
      accepted: delivery.accepted,
      gstRate: rate,
      printerDisplayName: saved.displayName,
      lastError: delivery.accepted ? null : delivery.message,
      reprintedFromId: source.id,
      copyKind: source.copyKind,
    );
  }

  /// Deliver a fresh receipt and append history (billing hardware print).
  ///
  /// When [profile] is null, uses the base [ReceiptConfiguration].
  /// Set [openCashDrawer] to pulse the receipt printer after a successful
  /// write — no-op when the adapter reports no drawer capability.
  Future<PrintHistoryEntry> deliverReceipt({
    required RestaurantTable table,
    required OrderModel order,
    required PaymentMethod paymentMethod,
    double? gstRate,
    String? printerId,
    ReceiptCopyProfile? profile,
    bool openCashDrawer = false,
  }) async {
    final targetRole = profile?.targetPrinterRole ?? PrinterRole.receipt;
    final targetId =
        printerId ??
        profile?.printerId ??
        _configuration.printers.defaultIdFor(targetRole);
    if (targetId == null || targetId.isEmpty) {
      throw StateError(
        'No default ${targetRole.label.toLowerCase()} printer configured',
      );
    }
    final saved = _configuration.printers.printerById(targetId);
    if (saved == null) {
      throw StateError(
        '${targetRole.label} printer "$targetId" is not in preferences',
      );
    }
    _management.ensureAdapterFor(saved);
    final rate = gstRate ?? _configuration.restaurant.taxRate;
    final text = _receiptPrinter.buildReceipt(
      table: table,
      order: order,
      paymentMethod: paymentMethod,
      gstRate: rate,
      profile: profile,
    );
    final bytes = _receiptPrinter.buildEscPosBytes(
      table: table,
      order: order,
      paymentMethod: paymentMethod,
      gstRate: rate,
      capabilities: _management.capabilitiesOf(targetId),
      profile: profile,
    );
    final delivery = await _management.deliverEscPos(
      printerId: targetId,
      bytes: bytes,
    );
    final entry = recordReceipt(
      orderId: order.orderId,
      tableNumber: table.number,
      printerId: targetId,
      paymentMethod: paymentMethod,
      textPreview: text,
      byteCount: bytes.length,
      accepted: delivery.accepted,
      gstRate: rate,
      printerDisplayName: saved.displayName,
      lastError: delivery.accepted ? null : delivery.message,
      copyKind: profile?.kind,
    );
    if (openCashDrawer) {
      await _maybeOpenCashDrawer(targetId);
    }
    return entry;
  }

  /// Prints each enabled [ReceiptCopyProfile] via the same receipt pipeline.
  ///
  /// One [PrinterService] → encode → [deliverEscPos] pass per physical copy.
  /// [openCashDrawer] pulses the default receipt printer once after copies,
  /// not once per copy.
  Future<List<PrintHistoryEntry>> deliverReceiptCopies({
    required RestaurantTable table,
    required OrderModel order,
    required PaymentMethod paymentMethod,
    double? gstRate,
    List<ReceiptCopyProfile>? profiles,
    bool openCashDrawer = false,
  }) async {
    final targets = profiles ?? _configuration.receipt.enabledCopyProfiles;
    final entries = <PrintHistoryEntry>[];
    for (final profile in targets) {
      for (var i = 0; i < profile.copies; i++) {
        entries.add(
          await deliverReceipt(
            table: table,
            order: order,
            paymentMethod: paymentMethod,
            gstRate: gstRate,
            profile: profile,
          ),
        );
      }
    }
    if (openCashDrawer) {
      await _maybeOpenCashDrawer(_drawerPrinterId(entries));
    }
    return entries;
  }

  String? _drawerPrinterId(List<PrintHistoryEntry> entries) {
    final receiptId = _configuration.printers.defaultReceiptPrinterId;
    if (receiptId != null && receiptId.isNotEmpty) return receiptId;
    for (final entry in entries) {
      final id = entry.printerId;
      if (id != null && id.isNotEmpty) return id;
    }
    return null;
  }

  /// Capability-gated drawer kick — never fails the receipt job.
  Future<CashDrawerResult?> _maybeOpenCashDrawer(String? printerId) async {
    if (printerId == null || printerId.isEmpty) return null;
    try {
      return await _management.openCashDrawer(printerId: printerId);
    } catch (_) {
      return CashDrawerResult(
        accepted: false,
        byteCount: 0,
        message: 'Cash drawer pulse skipped for "$printerId"',
      );
    }
  }

  ReceiptCopyProfile _fallbackProfile(ReceiptCopyKind kind) {
    return switch (kind) {
      ReceiptCopyKind.customer => ReceiptCopyProfile.customer(),
      ReceiptCopyKind.merchant => ReceiptCopyProfile.merchant(),
      ReceiptCopyKind.kitchen => ReceiptCopyProfile.kitchen(),
    };
  }

  void _trim() {
    while (_entries.length > maxEntries) {
      _entries.removeLast();
    }
    unawaited(_trimStore());
  }

  Future<void> _trimStore() async {
    try {
      await _store.trimHistory(keep: maxEntries);
    } catch (_) {
      // Closed DB during dispose / test teardown must not fail the print path.
    }
  }

  Future<void> _persistEntry(PrintHistoryEntry entry) async {
    try {
      await _store.upsertHistoryEntry(entry);
    } catch (_) {}
  }

  /// Reloads searchable history after process restart.
  Future<void> restoreFromStore() async {
    final stored = await _store.loadHistory(limit: maxEntries);
    _entries
      ..clear()
      ..addAll(stored);
    notifyListeners();
  }

  @visibleForTesting
  void resetForTesting() {
    _entries.clear();
  }
}
