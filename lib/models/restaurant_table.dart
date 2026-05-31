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

  RestaurantTable copyWith({
    int? id,
    int? number,
    int? seats,
    TableStatus? status,
  }) {
    return RestaurantTable(
      id: id ?? this.id,
      number: number ?? this.number,
      seats: seats ?? this.seats,
      status: status ?? this.status,
    );
  }
}
