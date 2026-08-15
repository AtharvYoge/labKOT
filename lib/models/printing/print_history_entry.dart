import '../billing/payment_method.dart';
import '../configuration/configuration_sections.dart';
import '../order_item.dart';
import 'kitchen_print_job.dart';
import 'print_document.dart';

/// Origin of a [PrintHistoryEntry] in the session print log.
enum PrintHistorySource {
  kitchenJob,
  receipt,
  test,
}

extension PrintHistorySourceX on PrintHistorySource {
  String get label => switch (this) {
        PrintHistorySource.kitchenJob => 'Kitchen',
        PrintHistorySource.receipt => 'Receipt',
        PrintHistorySource.test => 'Test',
      };

  static PrintHistorySource parse(String? raw) {
    for (final value in PrintHistorySource.values) {
      if (value.name == raw) return value;
    }
    return PrintHistorySource.test;
  }
}

/// Session print history row — searchable metadata + rebuild hooks.
///
/// Does not store ESC/POS bytes. Reprint always re-runs
/// [KitchenPrintDocumentBuilder] / [PrinterService] → encode → [deliverEscPos].
class PrintHistoryEntry {
  PrintHistoryEntry({
    required this.id,
    required this.kind,
    required this.source,
    required this.status,
    required this.createdAt,
    this.completedAt,
    this.orderId,
    this.tableNumber,
    this.printerId,
    this.printerDisplayName,
    this.stationId,
    this.courseId,
    this.courseLabel,
    this.ticketKind = KitchenTicketKind.kot,
    this.reason,
    this.textPreview,
    this.byteCount,
    this.lastError,
    this.attempts = 0,
    this.itemsSnapshot,
    this.paymentMethod,
    this.gstRate,
    this.charactersPerLine,
    this.copyKind,
    this.isReprint = false,
    this.reprintedFromId,
  });

  final String id;
  final PrintJobKind kind;
  final PrintHistorySource source;
  KitchenPrintJobStatus status;
  final DateTime createdAt;
  DateTime? completedAt;

  final String? orderId;
  final int? tableNumber;
  String? printerId;
  String? printerDisplayName;
  String? stationId;
  String? courseId;
  String? courseLabel;
  KitchenTicketKind ticketKind;
  String? reason;
  String? textPreview;
  int? byteCount;
  String? lastError;
  int attempts;

  /// KOT rebuild lines (preferred over live order edits).
  List<OrderItem>? itemsSnapshot;

  /// Receipt rebuild params — composition stays in [PrinterService].
  PaymentMethod? paymentMethod;
  double? gstRate;
  int? charactersPerLine;

  /// Which receipt copy profile produced this history row (if any).
  ReceiptCopyKind? copyKind;

  final bool isReprint;
  final String? reprintedFromId;

  bool get canReprint =>
      status == KitchenPrintJobStatus.printed ||
      status == KitchenPrintJobStatus.failed;

  static String nextId(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch}';

  /// Mirror a kitchen queue job into history (same id for correlation).
  factory PrintHistoryEntry.fromKitchenJob(
    KitchenPrintJob job, {
    String? printerDisplayName,
  }) {
    return PrintHistoryEntry(
      id: job.id,
      kind: PrintJobKind.kot,
      source: PrintHistorySource.kitchenJob,
      status: job.status,
      createdAt: job.createdAt,
      completedAt: job.status.isTerminal ? DateTime.now() : null,
      orderId: job.orderId,
      tableNumber: job.tableNumber,
      printerId: job.printerId,
      printerDisplayName: printerDisplayName,
      stationId: job.stationId,
      courseId: job.courseId,
      courseLabel: job.courseLabel,
      ticketKind: job.ticketKind,
      reason: job.reason,
      textPreview: job.textPreview,
      byteCount: job.byteCount,
      lastError: job.lastError,
      attempts: job.attempts,
      itemsSnapshot: job.itemsSnapshot == null
          ? null
          : List<OrderItem>.from(job.itemsSnapshot!),
      charactersPerLine: null,
    );
  }

  void applyKitchenJob(
    KitchenPrintJob job, {
    String? printerDisplayName,
  }) {
    status = job.status;
    printerId = job.printerId ?? printerId;
    if (printerDisplayName != null) {
      this.printerDisplayName = printerDisplayName;
    }
    stationId = job.stationId ?? stationId;
    courseId = job.courseId ?? courseId;
    courseLabel = job.courseLabel ?? courseLabel;
    ticketKind = job.ticketKind;
    reason = job.reason ?? reason;
    textPreview = job.textPreview ?? textPreview;
    byteCount = job.byteCount ?? byteCount;
    lastError = job.lastError;
    attempts = job.attempts;
    if (job.itemsSnapshot != null) {
      itemsSnapshot = List<OrderItem>.from(job.itemsSnapshot!);
    }
    if (job.status.isTerminal) {
      completedAt ??= DateTime.now();
    }
  }

  Map<String, dynamic> toMap() => {
        'entry_id': id,
        'kind': kind.name,
        'source': source.name,
        'status': status.name,
        'created_at': createdAt.millisecondsSinceEpoch,
        'completed_at': completedAt?.millisecondsSinceEpoch,
        'order_id': orderId,
        'table_number': tableNumber,
        'printer_id': printerId,
        'printer_display_name': printerDisplayName,
        'station_id': stationId,
        'course_id': courseId,
        'course_label': courseLabel,
        'ticket_kind': ticketKind.name,
        'reason': reason,
        'text_preview': textPreview,
        'byte_count': byteCount,
        'last_error': lastError,
        'attempts': attempts,
        'items_json': itemsSnapshot == null
            ? null
            : [
                for (final item in itemsSnapshot!) item.toJson(),
              ],
        'payment_method': paymentMethod?.name,
        'gst_rate': gstRate,
        'characters_per_line': charactersPerLine,
        'copy_kind': copyKind?.name,
        'is_reprint': isReprint,
        'reprinted_from_id': reprintedFromId,
      };

  factory PrintHistoryEntry.fromMap(Map<String, dynamic> map) {
    final rawItems = map['items_json'];
    List<OrderItem>? items;
    if (rawItems is List) {
      items = [
        for (final entry in rawItems)
          if (entry is Map)
            OrderItem.fromJson(Map<String, dynamic>.from(entry)),
      ];
    }
    final copyRaw = map['copy_kind']?.toString();
    return PrintHistoryEntry(
      id: map['entry_id']?.toString() ?? PrintHistoryEntry.nextId('hst'),
      kind: PrintJobKindX.parse(map['kind']?.toString()),
      source: PrintHistorySourceX.parse(map['source']?.toString()),
      status: KitchenPrintJobStatusX.parse(map['status']?.toString()),
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num?)?.toInt() ?? 0,
      ),
      completedAt: map['completed_at'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              (map['completed_at'] as num).toInt(),
            ),
      orderId: map['order_id']?.toString(),
      tableNumber: (map['table_number'] as num?)?.toInt(),
      printerId: map['printer_id']?.toString(),
      printerDisplayName: map['printer_display_name']?.toString(),
      stationId: map['station_id']?.toString(),
      courseId: map['course_id']?.toString(),
      courseLabel: map['course_label']?.toString(),
      ticketKind: KitchenTicketKindX.parse(map['ticket_kind']?.toString()),
      reason: map['reason']?.toString(),
      textPreview: map['text_preview']?.toString(),
      byteCount: (map['byte_count'] as num?)?.toInt(),
      lastError: map['last_error']?.toString(),
      attempts: (map['attempts'] as num?)?.toInt() ?? 0,
      itemsSnapshot: items,
      paymentMethod: map['payment_method'] == null
          ? null
          : PaymentMethodX.parse(map['payment_method']?.toString()),
      gstRate: (map['gst_rate'] as num?)?.toDouble(),
      charactersPerLine: (map['characters_per_line'] as num?)?.toInt(),
      copyKind: copyRaw == null || copyRaw.isEmpty
          ? null
          : ReceiptCopyKindX.parse(copyRaw),
      isReprint: map['is_reprint'] == true || map['is_reprint'] == 1,
      reprintedFromId: map['reprinted_from_id']?.toString(),
    );
  }
}
