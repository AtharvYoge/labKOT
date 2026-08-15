import '../order_item.dart';

/// Kitchen slip kind — layout header only; encode path stays [PrintJobKind.kot].
enum KitchenTicketKind {
  kot,
  voidTicket,
  cancelTicket,
}

extension KitchenTicketKindX on KitchenTicketKind {
  String get headerLabel => switch (this) {
        KitchenTicketKind.kot => 'KOT',
        KitchenTicketKind.voidTicket => 'VOID',
        KitchenTicketKind.cancelTicket => 'CANCEL',
      };

  String get storageValue => name;

  bool get isNormal => this == KitchenTicketKind.kot;

  static KitchenTicketKind parse(String? raw) {
    for (final value in KitchenTicketKind.values) {
      if (value.name == raw) return value;
    }
    return KitchenTicketKind.kot;
  }
}

/// Lifecycle of a session-scoped kitchen (KOT) print job.
enum KitchenPrintJobStatus {
  queued,
  printing,
  printed,
  failed,
}

extension KitchenPrintJobStatusX on KitchenPrintJobStatus {
  String get label => switch (this) {
        KitchenPrintJobStatus.queued => 'Queued',
        KitchenPrintJobStatus.printing => 'Printing',
        KitchenPrintJobStatus.printed => 'Printed',
        KitchenPrintJobStatus.failed => 'Failed',
      };

  bool get isTerminal =>
      this == KitchenPrintJobStatus.printed ||
      this == KitchenPrintJobStatus.failed;

  static KitchenPrintJobStatus parse(String? raw) {
    for (final value in KitchenPrintJobStatus.values) {
      if (value.name == raw) return value;
    }
    return KitchenPrintJobStatus.failed;
  }
}

/// In-memory kitchen print job — also persisted via [PrintJobRepository].
class KitchenPrintJob {
  KitchenPrintJob({
    required this.id,
    required this.orderId,
    required this.tableNumber,
    required this.createdAt,
    this.printerId,
    this.stationId,
    this.courseId,
    this.courseLabel,
    this.ticketKind = KitchenTicketKind.kot,
    this.reason,
    this.itemsSnapshot,
    this.status = KitchenPrintJobStatus.queued,
    this.attempts = 0,
    this.maxAttempts = 3,
    this.lastError,
    this.textPreview,
    this.byteCount,
  });

  final String id;
  final String orderId;
  final int tableNumber;
  final DateTime createdAt;

  String? printerId;

  /// Station label from the routed [SavedPrinter], when set.
  String? stationId;

  /// Course id when this job is a course-specific ticket slice.
  String? courseId;

  /// Display label for the course ticket header.
  String? courseLabel;

  /// Normal KOT vs VOID / CANCEL slip (same ESC/POS job kind).
  KitchenTicketKind ticketKind;

  /// Optional void/cancel reason printed under notes.
  String? reason;

  /// Filtered order lines for this route (null = print full order).
  List<OrderItem>? itemsSnapshot;

  KitchenPrintJobStatus status;
  int attempts;
  int maxAttempts;
  String? lastError;
  String? textPreview;
  int? byteCount;

  bool get canRetry => status == KitchenPrintJobStatus.failed;

  KitchenPrintJob copy() {
    return KitchenPrintJob(
      id: id,
      orderId: orderId,
      tableNumber: tableNumber,
      createdAt: createdAt,
      printerId: printerId,
      stationId: stationId,
      courseId: courseId,
      courseLabel: courseLabel,
      ticketKind: ticketKind,
      reason: reason,
      itemsSnapshot: itemsSnapshot == null
          ? null
          : List<OrderItem>.from(itemsSnapshot!),
      status: status,
      attempts: attempts,
      maxAttempts: maxAttempts,
      lastError: lastError,
      textPreview: textPreview,
      byteCount: byteCount,
    );
  }

  /// Snapshot fields used when building the document (order may change later).
  static String nextId() =>
      'kot-${DateTime.now().microsecondsSinceEpoch}';

  Map<String, dynamic> toMap() => {
        'job_id': id,
        'order_id': orderId,
        'table_number': tableNumber,
        'created_at': createdAt.millisecondsSinceEpoch,
        'printer_id': printerId,
        'station_id': stationId,
        'course_id': courseId,
        'course_label': courseLabel,
        'ticket_kind': ticketKind.name,
        'reason': reason,
        'items_json': itemsSnapshot == null
            ? null
            : [
                for (final item in itemsSnapshot!) item.toJson(),
              ],
        'status': status.name,
        'attempts': attempts,
        'max_attempts': maxAttempts,
        'last_error': lastError,
        'text_preview': textPreview,
        'byte_count': byteCount,
      };

  factory KitchenPrintJob.fromMap(Map<String, dynamic> map) {
    final rawItems = map['items_json'];
    List<OrderItem>? items;
    if (rawItems is List) {
      items = [
        for (final entry in rawItems)
          if (entry is Map)
            OrderItem.fromJson(Map<String, dynamic>.from(entry)),
      ];
    }
    return KitchenPrintJob(
      id: map['job_id']?.toString() ?? KitchenPrintJob.nextId(),
      orderId: map['order_id']?.toString() ?? '',
      tableNumber: (map['table_number'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num?)?.toInt() ?? 0,
      ),
      printerId: map['printer_id']?.toString(),
      stationId: map['station_id']?.toString(),
      courseId: map['course_id']?.toString(),
      courseLabel: map['course_label']?.toString(),
      ticketKind: KitchenTicketKindX.parse(map['ticket_kind']?.toString()),
      reason: map['reason']?.toString(),
      itemsSnapshot: items,
      status: KitchenPrintJobStatusX.parse(map['status']?.toString()),
      attempts: (map['attempts'] as num?)?.toInt() ?? 0,
      maxAttempts: (map['max_attempts'] as num?)?.toInt() ?? 3,
      lastError: map['last_error']?.toString(),
      textPreview: map['text_preview']?.toString(),
      byteCount: (map['byte_count'] as num?)?.toInt(),
    );
  }
}
