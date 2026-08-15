import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/models/order_item.dart';
import 'package:restaurant_pos/models/order_model.dart';
import 'package:restaurant_pos/models/order_status.dart';
import 'package:restaurant_pos/models/printing/kitchen_print_job.dart';
import 'package:restaurant_pos/models/printing/print_document.dart';
import 'package:restaurant_pos/models/printing/printer_types.dart';
import 'package:restaurant_pos/services/configuration/configuration_service.dart';
import 'package:restaurant_pos/services/order_service.dart';
import 'package:restaurant_pos/services/printing/adapters/stub_printer_adapters.dart';
import 'package:restaurant_pos/services/printing/esc_pos_encoder.dart';
import 'package:restaurant_pos/services/printing/kitchen_print_document_builder.dart';
import 'package:restaurant_pos/services/printing/kitchen_print_router.dart';
import 'package:restaurant_pos/services/printing/kitchen_print_service.dart';
import 'package:restaurant_pos/services/printing/printer_management_service.dart';

import 'support/test_database.dart';

OrderModel _order({
  String id = 'ord-kot-1',
  int table = 4,
  String? notes = 'no onions',
}) {
  return OrderModel(
    orderId: id,
    tableNumber: table,
    items: const [
      OrderItem(name: 'Burger', quantity: 2, unitPrice: 120),
      OrderItem(name: 'Fries', quantity: 1, unitPrice: 80),
    ],
    timestamp: DateTime(2026, 8, 4, 21, 5),
    notes: notes,
    orderStatus: OrderStatus.newOrder,
  );
}

void main() {
  group('KitchenPrintDocumentBuilder', () {
    const builder = KitchenPrintDocumentBuilder();

    test('builds KOT text without prices or payment QR', () {
      final text = builder.buildText(_order());
      expect(text, contains('KOT'));
      expect(text, contains('Table 4'));
      expect(text, contains('2x Burger'));
      expect(text, contains('1x Fries'));
      expect(text, contains('Notes: no onions'));
      expect(text, contains('#ord-kot-1'));
      expect(text, isNot(contains('Pay:')));
      expect(text, isNot(contains('₹')));
      expect(text, isNot(contains('Subtotal')));
    });

    test('includes station label when provided', () {
      final text = builder.buildText(_order(), stationId: 'grill');
      expect(text, contains('grill'));
    });

    test('document uses PrintJobKind.kot and encodes ESC/POS', () {
      final doc = builder.buildDocument(_order());
      expect(doc.jobKind, PrintJobKind.kot);
      expect(doc.blocks.last, isA<PrintCut>());
      final bytes = EscPosEncoder().encode(doc);
      expect(bytes.take(2), [0x1B, 0x40]);
      expect(bytes, containsAllInOrder([0x1D, 0x56, 0x01]));
      expect(String.fromCharCodes(bytes), contains('Burger'));
    });

    test('void ticket uses VOID header and optional reason', () {
      final text = builder.buildText(
        _order(),
        ticketKind: KitchenTicketKind.voidTicket,
        reason: 'guest left',
      );
      expect(text, contains('VOID'));
      expect(text, isNot(contains('\nKOT\n')));
      expect(text, contains('VOID: guest left'));
      expect(text, contains('2x Burger'));
      expect(text, isNot(contains('₹')));
      final doc = builder.buildDocument(
        _order(),
        ticketKind: KitchenTicketKind.voidTicket,
      );
      expect(doc.jobKind, PrintJobKind.kot);
    });

    test('cancel ticket uses CANCEL header', () {
      final text = builder.buildText(
        _order(),
        ticketKind: KitchenTicketKind.cancelTicket,
        reason: 'wrong table',
      );
      expect(text, contains('CANCEL'));
      expect(text, contains('CANCEL: wrong table'));
      expect(text, isNot(contains('Pay:')));
    });
  });

  group('KitchenPrintService', () {
    late PrinterManagementService management;
    late KitchenPrintService kitchen;

    setUpAll(configureTestDatabase);

    setUp(() async {
      await resetTestDatabase();
      management = PrinterManagementService();
      management.resetForTesting();
      KitchenPrintService.instance.resetForTesting();

      final boot =
          OrderService.local(enablePolling: false, resetOnStart: true);
      await boot.initialized;
      boot.dispose();
      await ConfigurationService.instance.initialize(isOwner: true);

      kitchen = KitchenPrintService(
        management: management,
        configuration: ConfigurationService.instance,
      );
      kitchen.resetForTesting();
    });

    Future<void> enableKitchenPrinterWithDefault() async {
      final service = ConfigurationService.instance;
      await service.updateFeatures(
        service.features.withFlag('kitchenPrinter', true),
      );
      await service.updatePrinters(
        PrinterPreferences.defaults().remember(
          const SavedPrinter(
            id: 'sim-kitchen-1',
            displayName: 'Simulated Kitchen Printer',
            role: PrinterRole.kitchen,
          ),
        ),
      );
      management.ensureAdapterFor(
        const SavedPrinter(
          id: 'sim-kitchen-1',
          displayName: 'Simulated Kitchen Printer',
          role: PrinterRole.kitchen,
        ),
      );
    }

    test('enqueue is a no-op when kitchenPrinter flag is off', () async {
      expect(kitchen.isKitchenPrintingEnabled, isFalse);
      final job = await kitchen.enqueueForOrder(_order());
      expect(job, isNull);
      expect(kitchen.jobs, isEmpty);
    });

    test('fails when flag on but no kitchen printer configured', () async {
      final service = ConfigurationService.instance;
      await service.updateFeatures(
        service.features.withFlag('kitchenPrinter', true),
      );
      final job = await kitchen.enqueueForOrder(_order());
      expect(job, isNotNull);
      expect(job!.status, KitchenPrintJobStatus.failed);
      expect(job.lastError, contains('No default kitchen printer'));
    });

    test('happy path prints via stub kitchen adapter', () async {
      await enableKitchenPrinterWithDefault();
      final job = await kitchen.enqueueForOrder(_order());
      expect(job!.status, KitchenPrintJobStatus.printed);
      expect(job.printerId, 'sim-kitchen-1');
      expect(job.byteCount, greaterThan(20));
      expect(job.textPreview, contains('2x Burger'));
      final adapter =
          management.adapterFor('sim-kitchen-1')! as StubPrinterAdapter;
      expect(adapter.writeCount, greaterThan(0));
      expect(adapter.lastWrittenBytes.take(2), [0x1B, 0x40]);
    });

    test('retries after stub write rejection then succeeds', () async {
      await enableKitchenPrinterWithDefault();
      final adapter =
          management.adapterFor('sim-kitchen-1')! as StubPrinterAdapter;
      adapter.failNextWrite();

      final job = await kitchen.enqueueForOrder(_order(id: 'ord-retry'));
      // Rejected writes do not increment writeCount; only the success does.
      expect(job!.status, KitchenPrintJobStatus.printed);
      expect(job.attempts, greaterThanOrEqualTo(2));
      expect(adapter.writeCount, 1);
    });

    test('exhausts attempts then stays failed; manual retry works', () async {
      await enableKitchenPrinterWithDefault();
      final adapter =
          management.adapterFor('sim-kitchen-1')! as StubPrinterAdapter;
      final order = _order(id: 'ord-fail');
      adapter.failNextWrite();
      final job = await kitchen.enqueueForOrder(order, maxAttempts: 1);
      expect(job!.status, KitchenPrintJobStatus.failed);
      expect(job.attempts, 1);

      final ok = await kitchen.retry(job.id, order: order);
      expect(ok, isTrue);
      expect(job.status, KitchenPrintJobStatus.printed);
    });

    test('second enqueue after printed creates a new job', () async {
      await enableKitchenPrinterWithDefault();
      final first = await kitchen.enqueueForOrder(_order(id: 'ord-once'));
      expect(first!.status, KitchenPrintJobStatus.printed);
      final second = await kitchen.enqueueForOrder(_order(id: 'ord-once'));
      expect(second!.id, isNot(first.id));
      expect(kitchen.jobs.where((j) => j.orderId == 'ord-once'), hasLength(2));
    });

    test('void enqueue is not blocked by prior printed KOT', () async {
      await enableKitchenPrinterWithDefault();
      final adapter =
          management.adapterFor('sim-kitchen-1')! as StubPrinterAdapter;
      final kot = await kitchen.enqueueForOrder(_order(id: 'ord-void-active'));
      expect(kot!.status, KitchenPrintJobStatus.printed);
      expect(kot.ticketKind, KitchenTicketKind.kot);
      final writesAfterKot = adapter.writeCount;

      final voidJobs = await kitchen.enqueueVoidJobsForOrder(
        _order(id: 'ord-void-active'),
        reason: 'remake',
      );
      expect(voidJobs, isNotEmpty);
      expect(voidJobs.first.id, isNot(kot.id));
      expect(voidJobs.first.ticketKind, KitchenTicketKind.voidTicket);
      expect(voidJobs.first.status, KitchenPrintJobStatus.printed);
      expect(voidJobs.first.textPreview, contains('VOID'));
      expect(voidJobs.first.textPreview, contains('VOID: remake'));
      expect(adapter.writeCount, greaterThan(writesAfterKot));
    });

    test('cancel enqueue prints CANCEL slip', () async {
      await enableKitchenPrinterWithDefault();
      final jobs = await kitchen.enqueueCancelJobsForOrder(
        _order(id: 'ord-cancel'),
        reason: 'duplicate',
      );
      expect(jobs.single.status, KitchenPrintJobStatus.printed);
      expect(jobs.single.ticketKind, KitchenTicketKind.cancelTicket);
      expect(jobs.single.textPreview, contains('CANCEL'));
    });

    test('failed job is not treated as active; new enqueue is allowed', () async {
      await enableKitchenPrinterWithDefault();
      final adapter =
          management.adapterFor('sim-kitchen-1')! as StubPrinterAdapter;
      adapter.failNextWrite();
      final failed = await kitchen.enqueueForOrder(
        _order(id: 'ord-doomed'),
        maxAttempts: 1,
      );
      expect(failed!.status, KitchenPrintJobStatus.failed);

      final again = await kitchen.enqueueForOrder(_order(id: 'ord-doomed'));
      expect(again!.id, isNot(failed.id));
      expect(again.status, KitchenPrintJobStatus.printed);
    });

    test('category routing fans out filtered jobs to station printers', () async {
      final service = ConfigurationService.instance;
      await service.updateFeatures(
        service.features.withFlag('kitchenPrinter', true),
      );
      await service.updateWorkflow(
        WorkflowConfiguration.defaults()
            .upsertKitchenStation(
              const KitchenStation(id: 'grill', label: 'Hot Grill'),
            )
            .upsertKitchenStation(
              const KitchenStation(id: 'bar', label: 'Beverage Bar'),
            )
            .upsertKitchenStation(
              const KitchenStation(id: 'pass', label: 'Pass Window'),
            ),
      );
      await service.updatePrinters(
        PrinterPreferences.defaults()
            .remember(
              const SavedPrinter(
                id: 'grill',
                displayName: 'Grill',
                role: PrinterRole.kitchen,
                stationId: 'grill',
                categoryIds: ['mains'],
              ),
            )
            .remember(
              const SavedPrinter(
                id: 'bar',
                displayName: 'Bar',
                role: PrinterRole.kitchen,
                stationId: 'bar',
                categoryIds: ['drinks'],
              ),
            )
            .remember(
              const SavedPrinter(
                id: 'pass',
                displayName: 'Pass',
                role: PrinterRole.kitchen,
                stationId: 'pass',
              ),
            )
            .setDefault(role: PrinterRole.kitchen, printerId: 'pass'),
      );
      for (final id in ['grill', 'bar', 'pass']) {
        management.ensureAdapterFor(service.printers.printerById(id)!);
      }

      final order = OrderModel(
        orderId: 'ord-route',
        tableNumber: 2,
        items: const [
          OrderItem(
            name: 'Burger',
            quantity: 1,
            unitPrice: 10,
            categoryId: 'mains',
          ),
          OrderItem(
            name: 'Cola',
            quantity: 2,
            unitPrice: 3,
            categoryId: 'drinks',
          ),
          OrderItem(
            name: 'Soup',
            quantity: 1,
            unitPrice: 5,
            categoryId: 'starters',
          ),
        ],
        timestamp: DateTime(2026, 8, 4, 21, 5),
        orderStatus: OrderStatus.newOrder,
      );

      final jobs = await kitchen.enqueueRoutedJobsForOrder(order);
      expect(jobs, hasLength(3));
      expect(jobs.every((j) => j.status == KitchenPrintJobStatus.printed), isTrue);

      final byPrinter = {for (final job in jobs) job.printerId!: job};
      expect(byPrinter['grill']!.textPreview, contains('1x Burger'));
      expect(byPrinter['grill']!.textPreview, isNot(contains('Cola')));
      expect(byPrinter['grill']!.textPreview, contains('Hot Grill'));
      expect(byPrinter['bar']!.textPreview, contains('2x Cola'));
      expect(byPrinter['bar']!.textPreview, isNot(contains('Burger')));
      expect(byPrinter['bar']!.textPreview, contains('Beverage Bar'));
      expect(byPrinter['pass']!.textPreview, contains('1x Soup'));
      expect(byPrinter['pass']!.textPreview, isNot(contains('Burger')));
      expect(byPrinter['pass']!.textPreview, contains('Pass Window'));
    });
  });

  group('KitchenPrintRouter', () {
    const router = KitchenPrintRouter();

    test('legacy single catch-all kitchen prints full order', () {
      final prefs = PrinterPreferences.defaults().remember(
        const SavedPrinter(
          id: 'k1',
          displayName: 'Kitchen',
          role: PrinterRole.kitchen,
        ),
      );
      final routes = router.resolve(prefs: prefs, order: _order());
      expect(routes, hasLength(1));
      expect(routes.single.printer.id, 'k1');
      expect(routes.single.items, hasLength(2));
    });

    test('PrinterPreferences updateRouting persists station and categories', () {
      final prefs = PrinterPreferences.defaults()
          .remember(
            const SavedPrinter(
              id: 'k1',
              displayName: 'Kitchen',
              role: PrinterRole.kitchen,
            ),
          )
          .updateRouting(
            'k1',
            stationId: 'grill',
            categoryIds: ['mains', 'starters'],
          );
      final printer = prefs.printerById('k1')!;
      expect(printer.stationId, 'grill');
      expect(printer.categoryIds, ['mains', 'starters']);
      final restored = PrinterPreferences.fromJson(prefs.toJson());
      expect(restored.printerById('k1')!.stationId, 'grill');
      expect(restored.printerById('k1')!.categoryIds, ['mains', 'starters']);
    });

    test('separate course tickets expand after printer routing', () {
      final prefs = PrinterPreferences.defaults()
          .remember(
            const SavedPrinter(
              id: 'k1',
              displayName: 'Kitchen',
              role: PrinterRole.kitchen,
            ),
          )
          .withCourseTickets(
            enabled: true,
            separateTickets: true,
            courses: KitchenCourse.defaultsCatalog(),
          );
      final order = OrderModel(
        orderId: 'ord-courses',
        tableNumber: 1,
        items: const [
          OrderItem(
            name: 'Soup',
            quantity: 1,
            unitPrice: 5,
            categoryId: 'starters',
          ),
          OrderItem(
            name: 'Steak',
            quantity: 1,
            unitPrice: 20,
            categoryId: 'mains',
          ),
          OrderItem(
            name: 'Wine',
            quantity: 1,
            unitPrice: 8,
            categoryId: 'drinks',
          ),
        ],
        timestamp: DateTime(2026, 8, 4, 21, 5),
        orderStatus: OrderStatus.newOrder,
      );
      final routes = router.resolve(prefs: prefs, order: order);
      expect(routes, hasLength(3));
      expect(
        routes.map((r) => r.courseId).toSet(),
        containsAll(['appetizer', 'main', 'beverage']),
      );
      expect(
        routes.singleWhere((r) => r.courseId == 'main').items.single.name,
        'Steak',
      );
    });

    test('grouped course tickets keep one route and sort items', () {
      final prefs = PrinterPreferences.defaults()
          .remember(
            const SavedPrinter(
              id: 'k1',
              displayName: 'Kitchen',
              role: PrinterRole.kitchen,
            ),
          )
          .withCourseTickets(
            enabled: true,
            separateTickets: false,
            courses: KitchenCourse.defaultsCatalog(),
          );
      final order = OrderModel(
        orderId: 'ord-group',
        tableNumber: 1,
        items: const [
          OrderItem(
            name: 'Steak',
            quantity: 1,
            unitPrice: 20,
            categoryId: 'mains',
          ),
          OrderItem(
            name: 'Soup',
            quantity: 1,
            unitPrice: 5,
            categoryId: 'starters',
          ),
        ],
        timestamp: DateTime(2026, 8, 4, 21, 5),
        orderStatus: OrderStatus.newOrder,
      );
      final routes = router.resolve(prefs: prefs, order: order);
      expect(routes, hasLength(1));
      expect(routes.single.items.map((i) => i.name), ['Soup', 'Steak']);
    });
  });

  group('KitchenPrintDocumentBuilder courses', () {
    const builder = KitchenPrintDocumentBuilder();

    test('separate course ticket shows course header', () {
      final text = builder.buildText(
        _order(),
        courseLabel: 'Main',
      );
      expect(text, contains('MAIN'));
    });

    test('grouped courses print section headers', () {
      final prefs = PrinterPreferences.defaults().withCourseTickets(
        enabled: true,
        separateTickets: false,
        courses: KitchenCourse.defaultsCatalog(),
      );
      final order = OrderModel(
        orderId: 'ord-g',
        tableNumber: 3,
        items: const [
          OrderItem(
            name: 'Steak',
            quantity: 1,
            unitPrice: 20,
            categoryId: 'mains',
          ),
          OrderItem(
            name: 'Soup',
            quantity: 1,
            unitPrice: 5,
            categoryId: 'starters',
          ),
        ],
        timestamp: DateTime(2026, 8, 4, 21, 5),
        orderStatus: OrderStatus.newOrder,
      );
      final text = builder.buildText(
        order,
        groupByCourses: true,
        courses: prefs.kitchenCourses,
        resolveCourse: prefs.resolveCourseForItem,
      );
      expect(text, contains('--- APPETIZER ---'));
      expect(text, contains('--- MAIN ---'));
      expect(text.indexOf('Soup'), lessThan(text.indexOf('Steak')));
    });
  });
}
