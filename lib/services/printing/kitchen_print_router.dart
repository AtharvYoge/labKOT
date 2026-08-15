import '../../models/order_item.dart';
import '../../models/order_model.dart';
import '../../models/printing/printer_types.dart';
import '../../models/configuration/configuration_sections.dart';

/// One resolved kitchen destination for an order (printer + filtered lines).
class KitchenPrintRoute {
  const KitchenPrintRoute({
    required this.printer,
    required this.items,
    this.courseId,
    this.courseLabel,
  });

  final SavedPrinter printer;
  final List<OrderItem> items;

  /// When set, this route is a course-specific ticket slice.
  final String? courseId;
  final String? courseLabel;

  String? get stationId => printer.stationId;

  OrderModel applyTo(OrderModel order) => order.copyWith(items: items);
}

/// Resolves category / station / course kitchen print targets from
/// [PrinterPreferences].
///
/// Printer fan-out (category) runs first; optional course splitting expands
/// each printer route into per-course jobs when [PrinterPreferences.separateCourseTickets]
/// is enabled. Grouped course headers use the same pipeline with a single job.
class KitchenPrintRouter {
  const KitchenPrintRouter();

  List<KitchenPrintRoute> resolve({
    required PrinterPreferences prefs,
    required OrderModel order,
    String? printerId,
  }) {
    final printerRoutes = _resolvePrinterRoutes(
      prefs: prefs,
      order: order,
      printerId: printerId,
    );
    return _applyCourseSplit(printerRoutes, prefs);
  }

  List<KitchenPrintRoute> _resolvePrinterRoutes({
    required PrinterPreferences prefs,
    required OrderModel order,
    String? printerId,
  }) {
    if (printerId != null && printerId.isNotEmpty) {
      final forced = prefs.printerById(printerId);
      if (forced != null) {
        return [
          KitchenPrintRoute(printer: forced, items: order.items),
        ];
      }
      return [
        KitchenPrintRoute(
          printer: SavedPrinter(
            id: printerId,
            displayName: printerId,
            role: PrinterRole.kitchen,
          ),
          items: order.items,
        ),
      ];
    }

    final kitchens = prefs.kitchenPrinters;
    if (kitchens.isEmpty) {
      final defaultId = prefs.defaultIdFor(PrinterRole.kitchen);
      if (defaultId == null || defaultId.isEmpty) return const [];
      return [
        KitchenPrintRoute(
          printer: SavedPrinter(
            id: defaultId,
            displayName: defaultId,
            role: PrinterRole.kitchen,
          ),
          items: order.items,
        ),
      ];
    }

    final specialized = [
      for (final printer in kitchens)
        if (printer.isKitchenSpecialized) printer,
    ];
    final catchAlls = [
      for (final printer in kitchens)
        if (printer.isKitchenCatchAll) printer,
    ];

    if (specialized.isEmpty) {
      final preferred = prefs.defaultPrinterFor(PrinterRole.kitchen) ??
          (catchAlls.isNotEmpty ? catchAlls.first : kitchens.first);
      return [
        KitchenPrintRoute(printer: preferred, items: order.items),
      ];
    }

    final itemsByPrinter = <String, List<OrderItem>>{};
    void addItem(SavedPrinter printer, OrderItem item) {
      itemsByPrinter.putIfAbsent(printer.id, () => []).add(item);
    }

    final unmatched = <OrderItem>[];
    for (final item in order.items) {
      final category = item.categoryId?.trim();
      final matches = <SavedPrinter>[];
      if (category != null && category.isNotEmpty) {
        for (final printer in specialized) {
          if (printer.categoryIds.contains(category)) {
            matches.add(printer);
          }
        }
      }
      if (matches.isEmpty) {
        unmatched.add(item);
      } else {
        for (final printer in matches) {
          addItem(printer, item);
        }
      }
    }

    if (unmatched.isNotEmpty) {
      final sinks = <SavedPrinter>[
        if (catchAlls.isNotEmpty)
          ...catchAlls
        else if (prefs.defaultPrinterFor(PrinterRole.kitchen) != null)
          prefs.defaultPrinterFor(PrinterRole.kitchen)!
        else
          specialized.first,
      ];
      for (final sink in sinks) {
        for (final item in unmatched) {
          addItem(sink, item);
        }
      }
    }

    if (itemsByPrinter.isEmpty) {
      final fallback = prefs.defaultPrinterFor(PrinterRole.kitchen) ??
          kitchens.first;
      return [
        KitchenPrintRoute(printer: fallback, items: order.items),
      ];
    }

    final printerById = {
      for (final printer in kitchens) printer.id: printer,
    };
    return [
      for (final entry in itemsByPrinter.entries)
        if (printerById[entry.key] != null && entry.value.isNotEmpty)
          KitchenPrintRoute(
            printer: printerById[entry.key]!,
            items: entry.value,
          ),
    ];
  }

  /// Expands printer routes into per-course jobs when configured.
  List<KitchenPrintRoute> _applyCourseSplit(
    List<KitchenPrintRoute> routes,
    PrinterPreferences prefs,
  ) {
    if (!prefs.courseTicketsEnabled ||
        !prefs.separateCourseTickets ||
        prefs.kitchenCourses.isEmpty ||
        routes.isEmpty) {
      if (prefs.courseTicketsEnabled &&
          !prefs.separateCourseTickets &&
          prefs.kitchenCourses.isNotEmpty) {
        return [
          for (final route in routes)
            KitchenPrintRoute(
              printer: route.printer,
              items: sortItemsByCourse(route.items, prefs),
              courseId: route.courseId,
              courseLabel: route.courseLabel,
            ),
        ];
      }
      return routes;
    }

    final expanded = <KitchenPrintRoute>[];
    for (final route in routes) {
      final grouped = groupItemsByCourse(route.items, prefs);
      for (final group in grouped) {
        if (group.items.isEmpty) continue;
        expanded.add(
          KitchenPrintRoute(
            printer: route.printer,
            items: group.items,
            courseId: group.course.id,
            courseLabel: group.course.label,
          ),
        );
      }
    }
    return expanded.isEmpty ? routes : expanded;
  }

  /// Groups items by resolved course (stable course catalog order).
  static List<({KitchenCourse course, List<OrderItem> items})>
      groupItemsByCourse(
    List<OrderItem> items,
    PrinterPreferences prefs,
  ) {
    final buckets = <String, List<OrderItem>>{};
    final courseById = <String, KitchenCourse>{};
    for (final item in items) {
      final course = prefs.resolveCourseForItem(item);
      courseById.putIfAbsent(course.id, () => course);
      buckets.putIfAbsent(course.id, () => []).add(item);
    }
    final ordered = courseById.values.toList()
      ..sort((a, b) {
        final byOrder = a.sortOrder.compareTo(b.sortOrder);
        if (byOrder != 0) return byOrder;
        return a.id.compareTo(b.id);
      });
    return [
      for (final course in ordered)
        if (buckets[course.id]?.isNotEmpty == true)
          (course: course, items: buckets[course.id]!),
    ];
  }

  static List<OrderItem> sortItemsByCourse(
    List<OrderItem> items,
    PrinterPreferences prefs,
  ) {
    final grouped = groupItemsByCourse(items, prefs);
    return [
      for (final group in grouped) ...group.items,
    ];
  }
}
