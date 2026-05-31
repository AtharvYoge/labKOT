import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/order_status.dart';
import 'package:restaurant_pos/models/table_status.dart';
import 'package:restaurant_pos/utils/table_status_mapper.dart';

void main() {
  test('maps kitchen order status to table status', () {
    expect(
      TableStatusMapper.fromOrderStatus(OrderStatus.newOrder),
      TableStatus.occupied,
    );
    expect(
      TableStatusMapper.fromOrderStatus(OrderStatus.preparing),
      TableStatus.preparing,
    );
    expect(
      TableStatusMapper.fromOrderStatus(OrderStatus.ready),
      TableStatus.ready,
    );
    expect(TableStatusMapper.fromOrderStatus(null), TableStatus.available);
  });
}
