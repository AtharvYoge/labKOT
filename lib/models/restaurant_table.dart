import 'table_status.dart';

/// Restaurant table shown on the waiter tables grid.
class RestaurantTable {
  const RestaurantTable({
    required this.id,
    required this.number,
    required this.seats,
    required this.status,
  });

  final int id;
  final int number;
  final int seats;
  final TableStatus status;
}
