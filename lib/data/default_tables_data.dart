import '../models/restaurant_table.dart';
import '../models/table_status.dart';

/// Sample table layout for the waiter / tables screen.
/// Initial status is always [TableStatus.available]; [OrderService] updates live.
class DefaultTablesData {
  static final tables = List<RestaurantTable>.unmodifiable([
    const RestaurantTable(
      id: 1,
      number: 1,
      seats: 2,
      status: TableStatus.available,
    ),
    const RestaurantTable(
      id: 2,
      number: 2,
      seats: 2,
      status: TableStatus.available,
    ),
    const RestaurantTable(
      id: 3,
      number: 3,
      seats: 4,
      status: TableStatus.available,
    ),
    const RestaurantTable(
      id: 4,
      number: 4,
      seats: 4,
      status: TableStatus.available,
    ),
    const RestaurantTable(
      id: 5,
      number: 5,
      seats: 4,
      status: TableStatus.available,
    ),
    const RestaurantTable(
      id: 6,
      number: 6,
      seats: 6,
      status: TableStatus.available,
    ),
    const RestaurantTable(
      id: 7,
      number: 7,
      seats: 6,
      status: TableStatus.available,
    ),
    const RestaurantTable(
      id: 8,
      number: 8,
      seats: 8,
      status: TableStatus.available,
    ),
    const RestaurantTable(
      id: 9,
      number: 9,
      seats: 2,
      status: TableStatus.available,
    ),
    const RestaurantTable(
      id: 10,
      number: 10,
      seats: 4,
      status: TableStatus.available,
    ),
    const RestaurantTable(
      id: 11,
      number: 11,
      seats: 4,
      status: TableStatus.available,
    ),
    const RestaurantTable(
      id: 12,
      number: 12,
      seats: 6,
      status: TableStatus.available,
    ),
  ]);
}
