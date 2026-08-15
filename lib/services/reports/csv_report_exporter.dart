import 'dart:convert';

import '../../models/reports/sales_report.dart';
import '../../utils/date_time_formatter.dart';
import '../../utils/payment_method_label.dart';

/// Builds a machine-readable CSV (one transaction per row).
class CsvReportExporter {
  const CsvReportExporter();

  /// Returns UTF-8 CSV bytes. Throws if [report] is empty.
  List<int> buildBytes(SalesReport report) {
    if (report.isEmpty) {
      throw StateError('No sales found for selected period.');
    }
    final buffer = StringBuffer();
    buffer.writeln(
      'Date,Time,Table,Payment Method,Subtotal,Tax,Grand Total',
    );
    for (final sale in report.transactions) {
      buffer.writeln(
        [
          _csv(sale.paidDate),
          _csv(DateTimeFormatter.to12HourTime(sale.paidAt)),
          sale.tableNumber.toString(),
          _csv(paymentMethodLabel(sale.paymentMethod)),
          sale.subtotal.toStringAsFixed(2),
          sale.taxAmount.toStringAsFixed(2),
          sale.grandTotal.toStringAsFixed(2),
        ].join(','),
      );
    }
    return utf8.encode(buffer.toString());
  }

  String _csv(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}
