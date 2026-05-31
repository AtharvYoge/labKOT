import '../models/table_status.dart';
import 'order_service.dart';

/// Waiter-side table lifecycle after the kitchen finishes cooking.
class WaiterWorkflow {
  static Future<void> markFoodDelivered(
    OrderService service,
    int tableNumber,
  ) {
    return service.markFoodDelivered(tableNumber);
  }

  static Future<void> markBillRequested(
    OrderService service,
    int tableNumber,
  ) {
    return service.markBillRequested(tableNumber);
  }

  static bool canMarkFoodDelivered(TableStatus status) =>
      status == TableStatus.ready;

  static bool canRequestBill(TableStatus status) =>
      status == TableStatus.dining;
}
