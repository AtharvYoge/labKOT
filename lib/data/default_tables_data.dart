import '../models/restaurant_table.dart';
import '../models/table_status.dart';

/// Sample table layout for the waiter / tables screen.
/// Replace with Firebase or API data later.
class DefaultTablesData {
  static const tables = [
    RestaurantTable(id: 1, number: 1, seats: 2, status: TableStatus.free),
    RestaurantTable(id: 2, number: 2, seats: 2, status: TableStatus.occupied),
    RestaurantTable(id: 3, number: 3, seats: 4, status: TableStatus.free),
    RestaurantTable(id: 4, number: 4, seats: 4, status: TableStatus.reserved),
    RestaurantTable(id: 5, number: 5, seats: 4, status: TableStatus.occupied),
    RestaurantTable(id: 6, number: 6, seats: 6, status: TableStatus.free),
    RestaurantTable(id: 7, number: 7, seats: 6, status: TableStatus.free),
    RestaurantTable(id: 8, number: 8, seats: 8, status: TableStatus.reserved),
    RestaurantTable(id: 9, number: 9, seats: 2, status: TableStatus.occupied),
    RestaurantTable(id: 10, number: 10, seats: 4, status: TableStatus.free),
    RestaurantTable(id: 11, number: 11, seats: 4, status: TableStatus.free),
    RestaurantTable(id: 12, number: 12, seats: 6, status: TableStatus.occupied),
  ];
}
