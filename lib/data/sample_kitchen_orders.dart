import '../models/kitchen_order.dart';
import '../models/kitchen_order_line.dart';
import '../models/order_status.dart';

class SampleKitchenOrders {
  static List<KitchenOrder> initial() {
    final now = DateTime.now();

    return [
      KitchenOrder(
        id: 'o1',
        tableNumber: 5,
        createdAt: now.subtract(const Duration(minutes: 2)),
        notes: 'No onions on burger',
        items: const [
          KitchenOrderLine(name: 'Veggie Burger', quantity: 2),
          KitchenOrderLine(name: 'Iced Tea', quantity: 2),
        ],
      ),
      KitchenOrder(
        id: 'o2',
        tableNumber: 2,
        status: OrderStatus.preparing,
        createdAt: now.subtract(const Duration(minutes: 8)),
        items: const [
          KitchenOrderLine(name: 'Margherita Pizza', quantity: 1),
          KitchenOrderLine(name: 'Garlic Bread', quantity: 1),
        ],
      ),
      KitchenOrder(
        id: 'o3',
        tableNumber: 9,
        createdAt: now.subtract(const Duration(minutes: 1)),
        notes: 'Extra spicy',
        items: const [
          KitchenOrderLine(name: 'Grilled Chicken', quantity: 1),
          KitchenOrderLine(name: 'Fresh Lime Soda', quantity: 1),
        ],
      ),
      KitchenOrder(
        id: 'o4',
        tableNumber: 12,
        status: OrderStatus.ready,
        createdAt: now.subtract(const Duration(minutes: 15)),
        items: const [
          KitchenOrderLine(name: 'Pasta Alfredo', quantity: 2),
          KitchenOrderLine(name: 'Chocolate Brownie', quantity: 1),
        ],
      ),
      KitchenOrder(
        id: 'o5',
        tableNumber: 7,
        status: OrderStatus.preparing,
        createdAt: now.subtract(const Duration(minutes: 5)),
        notes: 'Allergy: peanuts',
        items: const [
          KitchenOrderLine(name: 'Spring Rolls', quantity: 3),
          KitchenOrderLine(name: 'Mango Lassi', quantity: 2),
        ],
      ),
    ];
  }
}
