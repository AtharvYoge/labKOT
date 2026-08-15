import '../../models/billing/payment_method.dart';
import '../../models/order_model.dart';
import '../../models/printing/print_history_entry.dart';
import '../../models/restaurant_table.dart';
import '../../models/table_status.dart';
import '../order_service.dart';
import '../printing/print_history_service.dart';

/// Billing-only actions. Keeps cashier flow separate from waiter/kitchen.
class BillingWorkflowService {
  static bool canMarkPaid(TableStatus status) => status == TableStatus.billing;

  static Future<void> markPaid(
    OrderService orderService,
    int tableNumber, {
    String paymentMethod = 'cash',
  }) {
    return orderService.completePayment(
      tableNumber,
      paymentMethod: paymentMethod,
    );
  }

  /// Production receipt print: [PrinterService] layout → ESC/POS → history.
  ///
  /// Optional cash-drawer pulse is capability-gated on the receipt printer.
  static Future<List<PrintHistoryEntry>> printReceipt({
    required RestaurantTable table,
    required OrderModel order,
    required PaymentMethod paymentMethod,
    double? gstRate,
    bool openCashDrawer = false,
  }) {
    return PrintHistoryService.instance.deliverReceiptCopies(
      table: table,
      order: order,
      paymentMethod: paymentMethod,
      gstRate: gstRate,
      openCashDrawer: openCashDrawer,
    );
  }
}
