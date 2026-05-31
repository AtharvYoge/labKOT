import '../../models/table_status.dart';
import '../order_service.dart';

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
}
