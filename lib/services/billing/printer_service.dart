import '../../models/order_model.dart';
import '../../models/restaurant_table.dart';
import '../../models/billing/payment_method.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/date_time_formatter.dart';

/// Receipt formatting and print simulation service.
///
/// Future: replace this simulation with actual ESC/POS printer integration.
class PrinterService {
  /// Returns printable receipt text for preview/logging.
  String buildReceipt({
    required RestaurantTable table,
    required OrderModel order,
    required PaymentMethod paymentMethod,
    double gstRate = 0.05,
  }) {
    final itemLines = order.items
        .map(
          (item) =>
              '${item.name.padRight(18)} x${item.quantity}  ${CurrencyFormatter.format(item.lineTotal)}',
        )
        .join('\n');

    return '''
==============================
       Restaurant POS
        BILL RECEIPT
==============================
Table: ${table.number}
Order: ${order.orderId}
Order Time: ${DateTimeFormatter.toDateAndTime(order.timestamp)}
Bill Requested: ${order.billRequestedAt != null ? DateTimeFormatter.toDateAndTime(order.billRequestedAt!) : '-'}
------------------------------
$itemLines
------------------------------
Subtotal: ${order.formattedTotal}
GST (${(gstRate * 100).toStringAsFixed(0)}%): ${order.formattedGst(rate: gstRate)}
TOTAL: ${order.formattedFinalTotal(rate: gstRate)}
Payment: ${paymentMethod.label}
==============================
Thank you. Visit again!
==============================
''';
  }

  /// Simulates a print action for now.
  String print({
    required RestaurantTable table,
    required OrderModel order,
    required PaymentMethod paymentMethod,
    double gstRate = 0.05,
  }) {
    return buildReceipt(
      table: table,
      order: order,
      paymentMethod: paymentMethod,
      gstRate: gstRate,
    );
  }
}
