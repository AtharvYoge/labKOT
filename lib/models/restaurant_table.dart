import 'table_status.dart';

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
