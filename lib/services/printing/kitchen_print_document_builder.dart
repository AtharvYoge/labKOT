import '../../models/order_item.dart';
import '../../models/order_model.dart';
import '../../models/printing/kitchen_print_job.dart';
import '../../models/printing/print_document.dart';
import '../../models/printing/printer_types.dart';
import '../../utils/date_time_formatter.dart';

/// Builds kitchen-ticket [PrintDocument]s from [OrderModel]s.
///
/// Independent of [ReceiptRuntime] — KOT tickets omit prices, tax, and payment
/// QR. Output uses [PrintJobKind.kot] for the existing ESC/POS encoder.
///
/// Optional course headers and [KitchenTicketKind] VOID / CANCEL titles reuse
/// the same layout pipeline as normal KOTs.
class KitchenPrintDocumentBuilder {
  const KitchenPrintDocumentBuilder({this.charactersPerLine = 32});

  final int charactersPerLine;

  /// Human-readable KOT text (preview / diagnostics).
  String buildText(
    OrderModel order, {
    KitchenTicketKind ticketKind = KitchenTicketKind.kot,
    String? stationId,
    String? courseLabel,
    String? reason,
    bool groupByCourses = false,
    List<KitchenCourse> courses = const [],
    KitchenCourse Function(OrderItem item)? resolveCourse,
  }) {
    final width = charactersPerLine.clamp(16, 64);
    final rule = '=' * width;
    final dash = '-' * width;
    final station = stationId?.trim();
    final course = courseLabel?.trim();
    final voidReason = reason?.trim();
    final buffer = StringBuffer()
      ..writeln(rule)
      ..writeln(_center(ticketKind.headerLabel, width));
    if (course != null && course.isNotEmpty) {
      buffer.writeln(_center(course.toUpperCase(), width));
    }
    if (station != null && station.isNotEmpty) {
      buffer.writeln(_center(station, width));
    }
    buffer
      ..writeln(_center(order.tableLabel, width))
      ..writeln(dash);

    if (groupByCourses && courses.isNotEmpty && resolveCourse != null) {
      _writeGroupedItems(
        buffer,
        order.items,
        dash: dash,
        courses: courses,
        resolveCourse: resolveCourse,
      );
    } else {
      for (final item in order.items) {
        buffer.writeln('${item.quantity}x ${item.name}');
      }
    }

    buffer.writeln(dash);
    if (voidReason != null && voidReason.isNotEmpty) {
      buffer.writeln('${ticketKind.headerLabel}: $voidReason');
      buffer.writeln(dash);
    }
    final notes = order.notes?.trim();
    if (notes != null && notes.isNotEmpty) {
      buffer.writeln('Notes: $notes');
      buffer.writeln(dash);
    }
    buffer.writeln('#${order.orderId}');
    buffer.writeln(DateTimeFormatter.to12HourTime(order.timestamp));
    buffer.writeln(rule);
    return buffer.toString();
  }

  void _writeGroupedItems(
    StringBuffer buffer,
    List<OrderItem> items, {
    required String dash,
    required List<KitchenCourse> courses,
    required KitchenCourse Function(OrderItem item) resolveCourse,
  }) {
    final buckets = <String, List<OrderItem>>{};
    final labels = <String, String>{};
    final orders = <String, int>{};
    for (final course in courses) {
      labels[course.id] = course.label;
      orders[course.id] = course.sortOrder;
    }
    labels[KitchenCourse.otherId] = KitchenCourse.other.label;
    orders[KitchenCourse.otherId] = KitchenCourse.other.sortOrder;

    for (final item in items) {
      final course = resolveCourse(item);
      buckets.putIfAbsent(course.id, () => []).add(item);
      labels.putIfAbsent(course.id, () => course.label);
      orders.putIfAbsent(course.id, () => course.sortOrder);
    }

    final keys = buckets.keys.toList()
      ..sort((a, b) {
        final byOrder = (orders[a] ?? 999).compareTo(orders[b] ?? 999);
        if (byOrder != 0) return byOrder;
        return a.compareTo(b);
      });

    var first = true;
    for (final key in keys) {
      final group = buckets[key]!;
      if (group.isEmpty) continue;
      if (!first) buffer.writeln(dash);
      first = false;
      buffer.writeln('--- ${(labels[key] ?? key).toUpperCase()} ---');
      for (final item in group) {
        buffer.writeln('${item.quantity}x ${item.name}');
      }
    }
  }

  /// Structured document for [EscPosEncoder] (feed + cut appended).
  PrintDocument buildDocument(
    OrderModel order, {
    KitchenTicketKind ticketKind = KitchenTicketKind.kot,
    String? stationId,
    String? courseLabel,
    String? reason,
    bool groupByCourses = false,
    List<KitchenCourse> courses = const [],
    KitchenCourse Function(OrderItem item)? resolveCourse,
  }) {
    final text = buildText(
      order,
      ticketKind: ticketKind,
      stationId: stationId,
      courseLabel: courseLabel,
      reason: reason,
      groupByCourses: groupByCourses,
      courses: courses,
      resolveCourse: resolveCourse,
    );
    return PrintDocument.fromPlainText(
      text,
      charactersPerLine: charactersPerLine,
      jobKind: PrintJobKind.kot,
      appendCut: true,
    );
  }

  String _center(String text, int width) {
    if (text.length >= width) return text;
    final pad = width - text.length;
    final left = pad ~/ 2;
    return '${' ' * left}$text';
  }
}
