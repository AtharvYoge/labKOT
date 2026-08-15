import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/order_item.dart';
import '../../models/order_model.dart';
import '../../models/order_status.dart';
import '../../models/printing/kitchen_print_job.dart';
import '../../models/printing/print_document.dart';
import '../../models/printing/print_history_entry.dart';
import '../../models/printing/printer_types.dart';
import '../configuration/configuration_service.dart';
import '../database/print_job_repository.dart';
import 'esc_pos_encoder.dart';
import 'kitchen_print_document_builder.dart';
import 'kitchen_print_router.dart';
import 'print_history_service.dart';
import 'printer_management_service.dart';

/// Session kitchen (KOT) print pipeline — queued, retryable, stub-delivered.
///
/// Uses [PrinterPreferences] kitchen defaults / category-station routing and
/// the `kitchenPrinter` feature flag. Delivers via [PrinterManagementService]
/// / [PrinterAdapter] — no ReceiptRuntime redesign.
class KitchenPrintService extends ChangeNotifier {
  KitchenPrintService({
    KitchenPrintDocumentBuilder? documentBuilder,
    EscPosEncoder? encoder,
    PrinterManagementService? management,
    ConfigurationService? configuration,
    KitchenPrintRouter? router,
    PrintHistoryService? history,
    PrintJobRepository? store,
  })  : _documentBuilder =
            documentBuilder ?? const KitchenPrintDocumentBuilder(),
        _encoder = encoder ?? EscPosEncoder(),
        _management = management ?? PrinterManagementService.instance,
        _configuration = configuration ?? ConfigurationService.instance,
        _router = router ?? const KitchenPrintRouter(),
        _historyOverride = history,
        _store = store ?? PrintJobRepository();

  static final KitchenPrintService instance = KitchenPrintService();

  final KitchenPrintDocumentBuilder _documentBuilder;
  final EscPosEncoder _encoder;
  final PrinterManagementService _management;
  final ConfigurationService _configuration;
  final KitchenPrintRouter _router;
  final PrintHistoryService? _historyOverride;
  final PrintJobRepository _store;

  PrintHistoryService get _history =>
      _historyOverride ?? PrintHistoryService.instance;

  final List<KitchenPrintJob> _jobs = [];
  bool _draining = false;

  List<KitchenPrintJob> get jobs => List.unmodifiable(_jobs);

  List<KitchenPrintJob> get failedJobs => [
        for (final job in _jobs)
          if (job.status == KitchenPrintJobStatus.failed) job,
      ];

  List<KitchenPrintJob> get activeJobs => [
        for (final job in _jobs)
          if (job.status == KitchenPrintJobStatus.queued ||
              job.status == KitchenPrintJobStatus.printing)
            job,
      ];

  bool get isKitchenPrintingEnabled =>
      _configuration.features.isEnabled('kitchenPrinter');

  /// Preview text for an order (no queue / I/O).
  String buildKotText(
    OrderModel order, {
    int? charactersPerLine,
    String? stationId,
    String? courseLabel,
    String? reason,
    KitchenTicketKind ticketKind = KitchenTicketKind.kot,
    bool groupByCourses = false,
  }) {
    final prefs = _configuration.printers;
    final builder = charactersPerLine == null
        ? _documentBuilder
        : KitchenPrintDocumentBuilder(charactersPerLine: charactersPerLine);
    return builder.buildText(
      order,
      ticketKind: ticketKind,
      stationId: stationId,
      courseLabel: courseLabel,
      reason: reason,
      groupByCourses: groupByCourses,
      courses: prefs.kitchenCourses,
      resolveCourse: prefs.courseTicketsEnabled
          ? prefs.resolveCourseForItem
          : null,
    );
  }

  PrintDocument buildDocument(
    OrderModel order, {
    int? charactersPerLine,
    String? stationId,
    String? courseLabel,
    String? reason,
    KitchenTicketKind ticketKind = KitchenTicketKind.kot,
    bool groupByCourses = false,
  }) {
    final prefs = _configuration.printers;
    final builder = charactersPerLine == null
        ? _documentBuilder
        : KitchenPrintDocumentBuilder(charactersPerLine: charactersPerLine);
    return builder.buildDocument(
      order,
      ticketKind: ticketKind,
      stationId: stationId,
      courseLabel: courseLabel,
      reason: reason,
      groupByCourses: groupByCourses,
      courses: prefs.kitchenCourses,
      resolveCourse: prefs.courseTicketsEnabled
          ? prefs.resolveCourseForItem
          : null,
    );
  }

  List<int> buildEscPosBytes(
    OrderModel order, {
    int? charactersPerLine,
    String? stationId,
    String? courseLabel,
    String? reason,
    KitchenTicketKind ticketKind = KitchenTicketKind.kot,
    bool groupByCourses = false,
  }) {
    return _encoder.encode(
      buildDocument(
        order,
        charactersPerLine: charactersPerLine,
        stationId: stationId,
        courseLabel: courseLabel,
        reason: reason,
        ticketKind: ticketKind,
        groupByCourses: groupByCourses,
      ),
    );
  }

  /// Resolves kitchen routes for [order] using current printer preferences.
  List<KitchenPrintRoute> resolveRoutes(
    OrderModel order, {
    String? printerId,
  }) {
    return _router.resolve(
      prefs: _configuration.printers,
      order: order,
      printerId: printerId,
    );
  }

  /// Enqueues routed KOT job(s) for [order] when the kitchen printer feature is on.
  ///
  /// When no category routing is configured, behavior matches the legacy
  /// single-default-kitchen path. Returns null when the feature flag is off.
  /// Otherwise returns the primary job (first route) after draining.
  Future<KitchenPrintJob?> enqueueForOrder(
    OrderModel order, {
    String? printerId,
    int maxAttempts = 3,
    KitchenTicketKind ticketKind = KitchenTicketKind.kot,
    String? reason,
  }) async {
    final jobs = await enqueueRoutedJobsForOrder(
      order,
      printerId: printerId,
      maxAttempts: maxAttempts,
      ticketKind: ticketKind,
      reason: reason,
    );
    if (jobs.isEmpty) return null;
    return jobs.first;
  }

  /// VOID kitchen slips for [order] (or [items] subset) via the same router.
  Future<List<KitchenPrintJob>> enqueueVoidJobsForOrder(
    OrderModel order, {
    List<OrderItem>? items,
    String? printerId,
    String? reason,
    int maxAttempts = 3,
  }) {
    final target = items == null || items.isEmpty
        ? order
        : order.copyWith(items: items);
    return enqueueRoutedJobsForOrder(
      target,
      printerId: printerId,
      maxAttempts: maxAttempts,
      ticketKind: KitchenTicketKind.voidTicket,
      reason: reason,
    );
  }

  /// CANCEL kitchen slips for [order] via the same router.
  Future<List<KitchenPrintJob>> enqueueCancelJobsForOrder(
    OrderModel order, {
    String? printerId,
    String? reason,
    int maxAttempts = 3,
  }) {
    return enqueueRoutedJobsForOrder(
      order,
      printerId: printerId,
      maxAttempts: maxAttempts,
      ticketKind: KitchenTicketKind.cancelTicket,
      reason: reason,
    );
  }

  /// Fan-out enqueue: one job per resolved kitchen route.
  Future<List<KitchenPrintJob>> enqueueRoutedJobsForOrder(
    OrderModel order, {
    String? printerId,
    int maxAttempts = 3,
    KitchenTicketKind ticketKind = KitchenTicketKind.kot,
    String? reason,
  }) async {
    if (!isKitchenPrintingEnabled) return const [];

    final routes = resolveRoutes(order, printerId: printerId);
    if (routes.isEmpty) {
      // Preserve legacy failure path when no kitchen printer is configured.
      final existing = _findActiveJob(
        order.orderId,
        printerId: null,
        ticketKind: ticketKind,
      );
      if (existing != null) return [existing];

      final job = KitchenPrintJob(
        id: KitchenPrintJob.nextId(),
        orderId: order.orderId,
        tableNumber: order.tableNumber,
        createdAt: DateTime.now(),
        printerId: null,
        ticketKind: ticketKind,
        reason: reason,
        maxAttempts: maxAttempts,
        textPreview: buildKotText(
          order,
          ticketKind: ticketKind,
          reason: reason,
        ),
        itemsSnapshot: List.of(order.items),
      );
      _jobs.insert(0, job);
      _commitJob(job);
      notifyListeners();
      await processQueue(orderLookup: {order.orderId: order});
      return [job];
    }

    final created = <KitchenPrintJob>[];
    final now = DateTime.now();
    final prefs = _configuration.printers;
    final groupOnTicket = prefs.courseTicketsEnabled &&
        !prefs.separateCourseTickets &&
        prefs.kitchenCourses.isNotEmpty;

    for (final route in routes) {
      final active = _findActiveJob(
        order.orderId,
        printerId: route.printer.id,
        courseId: route.courseId,
        ticketKind: ticketKind,
      );
      if (active != null) {
        created.add(active);
        continue;
      }

      final routedOrder = route.applyTo(order);
      final stationLabel = _configuration.workflow
          .stationDisplayLabel(route.stationId);
      final job = KitchenPrintJob(
        id: KitchenPrintJob.nextId(),
        orderId: order.orderId,
        tableNumber: order.tableNumber,
        createdAt: now,
        printerId: route.printer.id,
        stationId: route.stationId,
        courseId: route.courseId,
        courseLabel: route.courseLabel,
        ticketKind: ticketKind,
        reason: reason,
        itemsSnapshot: List.of(route.items),
        maxAttempts: maxAttempts,
        textPreview: buildKotText(
          routedOrder,
          stationId: stationLabel,
          courseLabel: route.courseLabel,
          reason: reason,
          ticketKind: ticketKind,
          groupByCourses: groupOnTicket && route.courseId == null,
          charactersPerLine: route.printer.charactersPerLine,
        ),
      );
      _jobs.insert(0, job);
      created.add(job);
      _commitJob(job);
    }
    notifyListeners();
    await processQueue(orderLookup: {order.orderId: order});
    return created;
  }

  /// Processes queued jobs. Pass [orderLookup] when calling right after enqueue.
  Future<void> processQueue({
    Map<String, OrderModel> orderLookup = const {},
  }) async {
    if (_draining) return;
    _draining = true;
    try {
      while (true) {
        final next = _findQueuedJob();
        if (next == null) break;
        final order = orderLookup[next.orderId];
        if (order == null) {
          next.status = KitchenPrintJobStatus.failed;
          next.lastError = 'Order snapshot unavailable for ${next.orderId}';
          _commitJob(next);
          notifyListeners();
          continue;
        }
        await _printJob(next, order);
      }
    } finally {
      _draining = false;
    }
  }

  KitchenPrintJob? _findActiveJob(
    String orderId, {
    String? printerId,
    String? courseId,
    KitchenTicketKind ticketKind = KitchenTicketKind.kot,
  }) {
    for (final job in _jobs) {
      if (job.orderId != orderId) continue;
      if (job.ticketKind != ticketKind) continue;
      if (printerId != null && job.printerId != printerId) continue;
      if (courseId != job.courseId) continue;
      if (job.status == KitchenPrintJobStatus.queued ||
          job.status == KitchenPrintJobStatus.printing) {
        return job;
      }
    }
    return null;
  }

  KitchenPrintJob? _findQueuedJob() {
    for (final job in _jobs) {
      if (job.status == KitchenPrintJobStatus.queued) return job;
    }
    return null;
  }

  /// Re-queues a failed job (grants another attempt if exhausted).
  Future<bool> retry(
    String jobId, {
    required OrderModel order,
  }) async {
    KitchenPrintJob? job;
    for (final candidate in _jobs) {
      if (candidate.id == jobId) {
        job = candidate;
        break;
      }
    }
    if (job == null) return false;
    if (job.status != KitchenPrintJobStatus.failed) return false;
    if (job.attempts >= job.maxAttempts) {
      job.maxAttempts = job.attempts + 1;
    }
    job.status = KitchenPrintJobStatus.queued;
    job.lastError = null;
    _commitJob(job);
    notifyListeners();
    await processQueue(orderLookup: {order.orderId: order});
    return job.status == KitchenPrintJobStatus.printed;
  }

  Future<void> retryAllFailed({
    required OrderModel Function(String orderId) orderFor,
  }) async {
    final failed = failedJobs.toList();
    for (final job in failed) {
      if (!job.canRetry) continue;
      try {
        final order = orderFor(job.orderId);
        await retry(job.id, order: order);
      } catch (_) {
        // Skip missing orders.
      }
    }
  }

  Future<void> _printJob(KitchenPrintJob job, OrderModel order) async {
    final prefs = _configuration.printers;
    final printerId = job.printerId ?? prefs.defaultIdFor(PrinterRole.kitchen);
    if (printerId == null || printerId.isEmpty) {
      job.attempts += 1;
      job.status = KitchenPrintJobStatus.failed;
      job.lastError = 'No default kitchen printer configured';
      _commitJob(job);
      notifyListeners();
      return;
    }
    job.printerId = printerId;

    final saved = prefs.printerById(printerId);
    if (saved == null) {
      job.attempts += 1;
      job.status = KitchenPrintJobStatus.failed;
      job.lastError = 'Kitchen printer "$printerId" is not in preferences';
      _commitJob(job);
      notifyListeners();
      return;
    }

    final printOrder = job.itemsSnapshot == null || job.itemsSnapshot!.isEmpty
        ? order
        : order.copyWith(items: job.itemsSnapshot!);
    job.stationId ??= saved.stationId;
    final stationLabel =
        _configuration.workflow.stationDisplayLabel(job.stationId);
    final groupOnTicket = prefs.courseTicketsEnabled &&
        !prefs.separateCourseTickets &&
        prefs.kitchenCourses.isNotEmpty &&
        (job.courseId == null || job.courseId!.isEmpty);

    _management.ensureAdapterFor(saved);
    final builder = KitchenPrintDocumentBuilder(
      charactersPerLine: saved.charactersPerLine,
    );
    job.textPreview = builder.buildText(
      printOrder,
      ticketKind: job.ticketKind,
      stationId: stationLabel,
      courseLabel: job.courseLabel,
      reason: job.reason,
      groupByCourses: groupOnTicket,
      courses: prefs.kitchenCourses,
      resolveCourse:
          prefs.courseTicketsEnabled ? prefs.resolveCourseForItem : null,
    );
    final bytes = _encoder.encode(
      builder.buildDocument(
        printOrder,
        ticketKind: job.ticketKind,
        stationId: stationLabel,
        courseLabel: job.courseLabel,
        reason: job.reason,
        groupByCourses: groupOnTicket,
        courses: prefs.kitchenCourses,
        resolveCourse:
            prefs.courseTicketsEnabled ? prefs.resolveCourseForItem : null,
      ),
    );
    job.byteCount = bytes.length;

    // Attempt loop — queued/retryable without leaving the drain cycle early.
    while (job.attempts < job.maxAttempts) {
      job.status = KitchenPrintJobStatus.printing;
      job.attempts += 1;
      _commitJob(job, printerDisplayName: saved.displayName);
      notifyListeners();
      try {
        final result = await _management.deliverEscPos(
          printerId: printerId,
          bytes: bytes,
          connectIfNeeded: true,
        );
        if (result.accepted) {
          job.status = KitchenPrintJobStatus.printed;
          job.lastError = null;
          _commitJob(job, printerDisplayName: saved.displayName);
          notifyListeners();
          return;
        }
        job.lastError = result.message ?? 'Stub adapter rejected write';
      } catch (e) {
        job.lastError = e.toString();
      }
      if (job.attempts >= job.maxAttempts) break;
      // Brief yield before automatic retry.
      await Future<void>.delayed(Duration.zero);
    }

    job.status = KitchenPrintJobStatus.failed;
    _commitJob(job, printerDisplayName: saved.displayName);
    notifyListeners();
  }

  /// Reprint a completed kitchen history entry via [PrintHistoryService].
  Future<PrintHistoryEntry> reprintFromHistory(
    String historyId, {
    OrderModel? order,
    String? printerIdOverride,
  }) {
    return _history.reprintKot(
      historyId,
      order: order,
      printerIdOverride: printerIdOverride,
    );
  }

  void _commitJob(KitchenPrintJob job, {String? printerDisplayName}) {
    _history.recordKitchenJob(job, printerDisplayName: printerDisplayName);
    unawaited(_persistJob(job));
  }

  Future<void> _persistJob(KitchenPrintJob job) async {
    try {
      await _store.upsertKitchenJob(job);
    } catch (_) {}
  }

  OrderModel? _orderFromJob(KitchenPrintJob job) {
    final items = job.itemsSnapshot;
    if (items == null || items.isEmpty) return null;
    return OrderModel(
      orderId: job.orderId,
      tableNumber: job.tableNumber,
      items: items,
      timestamp: job.createdAt,
      orderStatus: OrderStatus.newOrder,
    );
  }

  /// Reloads queued/failed jobs after process restart and drains the queue.
  Future<void> restoreFromStore() async {
    final stored = await _store.loadKitchenJobs();
    _jobs
      ..clear()
      ..addAll([
        for (final job in stored)
          if (job.status != KitchenPrintJobStatus.printed)
            KitchenPrintJob(
              id: job.id,
              orderId: job.orderId,
              tableNumber: job.tableNumber,
              createdAt: job.createdAt,
              printerId: job.printerId,
              stationId: job.stationId,
              courseId: job.courseId,
              courseLabel: job.courseLabel,
              ticketKind: job.ticketKind,
              reason: job.reason,
              itemsSnapshot: job.itemsSnapshot,
              status: job.status == KitchenPrintJobStatus.printing
                  ? KitchenPrintJobStatus.queued
                  : job.status,
              attempts: job.attempts,
              maxAttempts: job.maxAttempts,
              lastError: job.lastError,
              textPreview: job.textPreview,
              byteCount: job.byteCount,
            ),
      ]);
    notifyListeners();
    if (_jobs.isEmpty || !isKitchenPrintingEnabled) return;
    final lookup = <String, OrderModel>{};
    for (final job in _jobs) {
      final order = _orderFromJob(job);
      if (order != null) lookup[job.orderId] = order;
    }
    await processQueue(orderLookup: lookup);
  }

  @visibleForTesting
  void resetForTesting() {
    _jobs.clear();
    _draining = false;
  }
}
