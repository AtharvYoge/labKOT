import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../models/reports/sales_report.dart';
import '../../utils/date_time_formatter.dart';
import '../../utils/payment_method_label.dart';

/// Builds a print-friendly black-and-white PDF closing report.
class PdfReportExporter {
  const PdfReportExporter();

  /// PDF Helvetica lacks ₹ — use ASCII currency for print reliability.
  static String money(double amount) {
    final negative = amount < 0;
    final abs = amount.abs().toStringAsFixed(2);
    return '${negative ? '-' : ''}INR $abs';
  }

  /// Returns PDF bytes. Throws if [report] is empty.
  Future<List<int>> buildBytes(SalesReport report) async {
    if (report.isEmpty) {
      throw StateError('No sales found for selected period.');
    }

    final doc = pw.Document();
    final s = report.summary;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (context) => [
          pw.Text(
            report.restaurantName,
            style: pw.TextStyle(
              fontSize: 18,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            '${report.preset.label} Report',
            style: const pw.TextStyle(fontSize: 12),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'Period: ${s.fromDate} to ${s.toDate}',
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.SizedBox(height: 16),
          pw.Text(
            'Daily Closing Summary',
            style: pw.TextStyle(
              fontSize: 13,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 8),
          _kv('Opening Date', s.fromDate),
          _kv('Closing Date', s.toDate),
          _kv('Revenue', money(s.revenue)),
          _kv('Transactions', '${s.orderCount}'),
          _kv('Average Bill', money(s.averageBill)),
          _kv('Cash', money(report.revenueForMethod('cash'))),
          _kv('UPI', money(report.revenueForMethod('upi'))),
          _kv('Card', money(report.revenueForMethod('card'))),
          _kv('Subtotal', money(s.subtotal)),
          _kv('Tax', money(s.taxCollected)),
          _kv('Grand Total', money(s.revenue)),
          pw.SizedBox(height: 16),
          pw.Text(
            'Payment Breakdown',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: const ['Method', 'Revenue', '%', 'Txns'],
            data: [
              for (final p in report.paymentBreakdown)
                [
                  paymentMethodLabel(p.method),
                  money(p.revenue),
                  '${p.percentage.toStringAsFixed(0)}%',
                  '${p.transactionCount}',
                ],
            ],
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
            ),
            cellStyle: const pw.TextStyle(fontSize: 9),
            border: pw.TableBorder.all(width: 0.4),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
          ),
          if (report.dailyBreakdown.length > 1) ...[
            pw.SizedBox(height: 16),
            pw.Text(
              'Daily Breakdown',
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headers: const ['Date', 'Orders', 'Revenue'],
              data: [
                for (final d in report.dailyBreakdown)
                  [
                    d.paidDate,
                    '${d.orderCount}',
                    money(d.revenue),
                  ],
              ],
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 9,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
              border: pw.TableBorder.all(width: 0.4),
              headerDecoration:
                  const pw.BoxDecoration(color: PdfColors.grey300),
            ),
          ],
          pw.SizedBox(height: 16),
          pw.Text(
            'Transactions',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: const [
              'Time',
              'Table',
              'Payment',
              'Subtotal',
              'Tax',
              'Total',
            ],
            data: [
              for (final sale in report.transactions)
                [
                  DateTimeFormatter.to12HourTime(sale.paidAt),
                  '${sale.tableNumber}',
                  paymentMethodLabel(sale.paymentMethod),
                  money(sale.subtotal),
                  money(sale.taxAmount),
                  money(sale.grandTotal),
                ],
            ],
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 8,
            ),
            cellStyle: const pw.TextStyle(fontSize: 8),
            border: pw.TableBorder.all(width: 0.3),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Generated by LabKOT Counter - Read-only ledger export',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
          ),
        ],
      ),
    );

    return doc.save();
  }

  pw.Widget _kv(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        children: [
          pw.SizedBox(
            width: 120,
            child: pw.Text(label, style: const pw.TextStyle(fontSize: 10)),
          ),
          pw.Expanded(
            child: pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
