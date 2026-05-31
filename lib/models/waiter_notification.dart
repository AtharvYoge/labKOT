/// Small message for the waiter UI (for example: kitchen marks order ready).
class WaiterNotification {
  const WaiterNotification({
    required this.id,
    required this.message,
    required this.createdAt,
    this.orderId,
    this.tableNumber,
  });

  final String id;
  final String message;
  final DateTime createdAt;
  final String? orderId;
  final int? tableNumber;
}
