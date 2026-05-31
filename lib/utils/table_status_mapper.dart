import '../models/order_status.dart';
import '../models/table_status.dart';

/// Maps kitchen [OrderStatus] to floor [TableStatus] for the first part of the lifecycle.
class TableStatusMapper {
  static TableStatus fromOrderStatus(OrderStatus? orderStatus) {
    if (orderStatus == null) return TableStatus.available;

    switch (orderStatus) {
      case OrderStatus.newOrder:
        return TableStatus.occupied;
      case OrderStatus.preparing:
        return TableStatus.preparing;
      case OrderStatus.ready:
        return TableStatus.ready;
    }
  }
}
