import 'package:excel/excel.dart';

import '../../models/reports/sales_report.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/date_time_formatter.dart';
import '../../utils/payment_method_label.dart';

/// Builds an `.xlsx` workbook with Summary + Transactions sheets.
class ExcelReportExporter {
  const ExcelReportExporter();

  /// Returns XLSX bytes. Throws if [report] is empty.
  List<int> buildBytes(SalesReport report) {
    if (report.isEmpty) {
      throw StateError('No sales found for selected period.');
    }

    final excel = Excel.createExcel();
    final summarySheet = excel['Summary'];
    excel.delete('Sheet1');

    _writeSummary(summarySheet, report);
    _writeTransactions(excel['Transactions'], report);

    final encoded = excel.encode();
    if (encoded == null) {
      throw StateError('Failed to encode Excel workbook.');
    }
    return encoded;
  }

  void _writeSummary(Sheet sheet, SalesReport report) {
    final s = report.summary;
    var row = 0;
    void line(String label, String value) {
      sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row))
          .value = TextCellValue(
        label,
      );
      sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row))
          .value = TextCellValue(
        value,
      );
      row++;
    }

    line('Restaurant', report.restaurantName);
    line('Report', report.preset.label);
    line('Opening Date', s.fromDate);
    line('Closing Date', s.toDate);
    line('Revenue', CurrencyFormatter.format(s.revenue));
    line('Transactions', '${s.orderCount}');
    line('Average Bill', CurrencyFormatter.format(s.averageBill));
    line('Subtotal', CurrencyFormatter.format(s.subtotal));
    line('Tax', CurrencyFormatter.format(s.taxCollected));
    line('Grand Total', CurrencyFormatter.format(s.revenue));
    row++;
    line('Payment Breakdown', '');
    for (final p in report.paymentBreakdown) {
      line(
        paymentMethodLabel(p.method),
        '${CurrencyFormatter.format(p.revenue)} '
        '(${p.percentage.toStringAsFixed(0)}% · ${p.transactionCount} txn)',
      );
    }

    sheet.setColumnWidth(0, 22);
    sheet.setColumnWidth(1, 36);
  }

  void _writeTransactions(Sheet sheet, SalesReport report) {
    const headers = [
      'Date',
      'Time',
      'Table',
      'Payment',
      'Subtotal',
      'Tax',
      'Grand Total',
    ];
    for (var c = 0; c < headers.length; c++) {
      sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0))
          .value = TextCellValue(
        headers[c],
      );
    }

    for (var i = 0; i < report.transactions.length; i++) {
      final sale = report.transactions[i];
      final r = i + 1;
      sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: r))
          .value = TextCellValue(
        sale.paidDate,
      );
      sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: r))
          .value = TextCellValue(
        DateTimeFormatter.to12HourTime(sale.paidAt),
      );
      sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: r))
          .value = IntCellValue(
        sale.tableNumber,
      );
      sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: r))
          .value = TextCellValue(
        paymentMethodLabel(sale.paymentMethod),
      );
      sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: r))
          .value = DoubleCellValue(
        sale.subtotal,
      );
      sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: r))
          .value = DoubleCellValue(
        sale.taxAmount,
      );
      sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: r))
          .value = DoubleCellValue(
        sale.grandTotal,
      );
    }

    for (var c = 0; c < headers.length; c++) {
      sheet.setColumnAutoFit(c);
    }
  }
}
