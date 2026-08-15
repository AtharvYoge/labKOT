import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/reports/sales_report.dart';
import 'package:restaurant_pos/models/sale.dart';
import 'package:restaurant_pos/models/sale_item.dart';
import 'package:restaurant_pos/services/database/sale_repository.dart';
import 'package:restaurant_pos/services/order_service.dart';
import 'package:restaurant_pos/services/reports/csv_report_exporter.dart';
import 'package:restaurant_pos/services/reports/excel_report_exporter.dart';
import 'package:restaurant_pos/services/reports/pdf_report_exporter.dart';
import 'package:restaurant_pos/services/reports/report_service.dart';

import 'support/test_database.dart';

void main() {
  setUpAll(configureTestDatabase);

  late SaleRepository sales;
  late ReportService reports;

  setUp(() async {
    await resetTestDatabase();
    final service =
        OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;
    service.dispose();
    sales = SaleRepository();
    reports = ReportService(saleRepository: sales);
  });

  Future<void> seed({
    required String id,
    required DateTime paidAt,
    required String method,
    required double grand,
    double? subtotal,
    double? tax,
  }) async {
    final sub = subtotal ?? (grand / 1.05);
    final t = tax ?? (grand - sub);
    await sales.insertSale(
      Sale(
        saleId: id,
        tableNumber: 2,
        paidAt: paidAt,
        paidDate: Sale.formatPaidDate(paidAt),
        paymentMethod: method,
        subtotal: sub,
        taxAmount: t,
        taxRate: 0.05,
        grandTotal: grand,
        itemCount: 1,
        lineCount: 1,
        items: [
          SaleItem(
            name: 'Item',
            quantity: 1,
            unitPrice: sub,
            lineTotal: sub,
          ),
        ],
      ),
    );
  }

  group('ReportFilter presets', () {
    test('today / yesterday / last7 / month ranges', () {
      final now = DateTime(2026, 7, 18, 15);
      final today = ReportFilter.fromPreset(
        QuickReportPreset.todayClosing,
        now: now,
      );
      expect(Sale.formatPaidDate(today.fromDate), '2026-07-18');
      expect(Sale.formatPaidDate(today.toDate), '2026-07-18');

      final y = ReportFilter.fromPreset(
        QuickReportPreset.yesterday,
        now: now,
      );
      expect(Sale.formatPaidDate(y.fromDate), '2026-07-17');

      final week = ReportFilter.fromPreset(
        QuickReportPreset.last7Days,
        now: now,
      );
      expect(Sale.formatPaidDate(week.fromDate), '2026-07-12');
      expect(Sale.formatPaidDate(week.toDate), '2026-07-18');

      final month = ReportFilter.fromPreset(
        QuickReportPreset.thisMonth,
        now: now,
      );
      expect(Sale.formatPaidDate(month.fromDate), '2026-07-01');
      expect(Sale.formatPaidDate(month.toDate), '2026-07-18');
    });
  });

  group('ReportService totals', () {
    test('date filtering and payment filter', () async {
      await seed(
        id: 'r1',
        paidAt: DateTime(2026, 7, 10, 10),
        method: 'cash',
        grand: 100,
      );
      await seed(
        id: 'r2',
        paidAt: DateTime(2026, 7, 15, 12),
        method: 'upi',
        grand: 200,
      );
      await seed(
        id: 'r3',
        paidAt: DateTime(2026, 7, 15, 18),
        method: 'cash',
        grand: 50,
      );
      await seed(
        id: 'r4',
        paidAt: DateTime(2026, 7, 20, 9),
        method: 'card',
        grand: 300,
      );

      final all = await reports.buildReport(
        filter: ReportFilter(
          fromDate: DateTime(2026, 7, 10),
          toDate: DateTime(2026, 7, 15),
        ),
        preset: QuickReportPreset.custom,
      );
      expect(all.summary.orderCount, 3);
      expect(all.summary.revenue, 350);
      expect(all.dailyBreakdown.length, 2);
      expect(all.transactions.length, 3);

      final cashOnly = await reports.buildReport(
        filter: ReportFilter(
          fromDate: DateTime(2026, 7, 10),
          toDate: DateTime(2026, 7, 15),
          paymentMethod: 'cash',
        ),
        preset: QuickReportPreset.custom,
      );
      expect(cashOnly.summary.orderCount, 2);
      expect(cashOnly.summary.revenue, 150);
      expect(cashOnly.paymentBreakdown.every((p) => p.method == 'cash'), isTrue);
    });

    test('empty period returns empty report', () async {
      final report = await reports.buildReport(
        filter: ReportFilter(
          fromDate: DateTime(2099, 1, 1),
          toDate: DateTime(2099, 1, 2),
        ),
        preset: QuickReportPreset.custom,
      );
      expect(report.isEmpty, isTrue);
      expect(report.transactions, isEmpty);
    });
  });

  group('Exporters', () {
    late SalesReport report;

    setUp(() async {
      await seed(
        id: 'e1',
        paidAt: DateTime(2026, 7, 18, 11, 30),
        method: 'cash',
        grand: 105,
        subtotal: 100,
        tax: 5,
      );
      await seed(
        id: 'e2',
        paidAt: DateTime(2026, 7, 18, 14, 0),
        method: 'upi',
        grand: 210,
        subtotal: 200,
        tax: 10,
      );
      report = await reports.buildReport(
        filter: ReportFilter(
          fromDate: DateTime(2026, 7, 18),
          toDate: DateTime(2026, 7, 18),
        ),
        preset: QuickReportPreset.todayClosing,
      );
    });

    test('CSV has header and one row per transaction', () {
      final bytes = const CsvReportExporter().buildBytes(report);
      final text = utf8.decode(bytes);
      final lines = text.trim().split('\n');
      expect(lines.first, contains('Date,Time,Table'));
      expect(lines.length, 3);
      expect(text, contains('Cash'));
      expect(text, contains('UPI'));
    });

    test('CSV refuses empty report', () {
      final empty = SalesReport(
        filter: ReportFilter(
          fromDate: DateTime(2026, 1, 1),
          toDate: DateTime(2026, 1, 1),
        ),
        preset: QuickReportPreset.custom,
        summary: RangeSalesSummary.empty(
          fromDate: '2026-01-01',
          toDate: '2026-01-01',
        ),
        paymentBreakdown: const [],
        dailyBreakdown: const [],
        transactions: const [],
      );
      expect(
        () => const CsvReportExporter().buildBytes(empty),
        throwsA(isA<StateError>()),
      );
    });

    test('Excel workbook encodes non-empty bytes', () {
      final bytes = const ExcelReportExporter().buildBytes(report);
      expect(bytes.length, greaterThan(100));
      // XLSX is a ZIP container.
      expect(bytes[0], 0x50); // P
      expect(bytes[1], 0x4B); // K
    });

    test('PDF generates non-empty document', () async {
      final bytes = await const PdfReportExporter().buildBytes(report);
      expect(bytes.length, greaterThan(100));
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    test('Excel and PDF refuse empty report', () async {
      final empty = SalesReport(
        filter: ReportFilter(
          fromDate: DateTime(2026, 1, 1),
          toDate: DateTime(2026, 1, 1),
        ),
        preset: QuickReportPreset.custom,
        summary: RangeSalesSummary.empty(
          fromDate: '2026-01-01',
          toDate: '2026-01-01',
        ),
        paymentBreakdown: const [],
        dailyBreakdown: const [],
        transactions: const [],
      );
      expect(
        () => const ExcelReportExporter().buildBytes(empty),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        const PdfReportExporter().buildBytes(empty),
        throwsA(isA<StateError>()),
      );
    });
  });
}
