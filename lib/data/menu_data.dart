import '../models/menu_category.dart';
import '../models/menu_item.dart';

/// Static menu catalog for the waiter screen.
/// Later: load from Firebase, API, or local database.
class MenuData {
  static const categories = [
    MenuCategory(id: 'starters', name: 'Starters'),
    MenuCategory(id: 'mains', name: 'Mains'),
    MenuCategory(id: 'drinks', name: 'Drinks'),
    MenuCategory(id: 'desserts', name: 'Desserts'),
  ];

  static const items = [
    MenuItem(
      id: 's1',
      categoryId: 'starters',
      name: 'Spring Rolls',
      price: 6.99,
    ),
    MenuItem(
      id: 's2',
      categoryId: 'starters',
      name: 'Garlic Bread',
      price: 4.50,
    ),
    MenuItem(
      id: 's3',
      categoryId: 'starters',
      name: 'Soup of the Day',
      price: 5.25,
    ),
    MenuItem(
      id: 'm1',
      categoryId: 'mains',
      name: 'Margherita Pizza',
      price: 12.99,
    ),
    MenuItem(
      id: 'm2',
      categoryId: 'mains',
      name: 'Grilled Chicken',
      price: 15.50,
    ),
    MenuItem(
      id: 'm3',
      categoryId: 'mains',
      name: 'Veggie Burger',
      price: 11.25,
    ),
    MenuItem(
      id: 'm4',
      categoryId: 'mains',
      name: 'Pasta Alfredo',
      price: 13.75,
    ),
    MenuItem(
      id: 'd1',
      categoryId: 'drinks',
      name: 'Iced Tea',
      price: 2.99,
    ),
    MenuItem(
      id: 'd2',
      categoryId: 'drinks',
      name: 'Fresh Lime Soda',
      price: 3.50,
    ),
    MenuItem(
      id: 'd3',
      categoryId: 'drinks',
      name: 'Mango Lassi',
      price: 4.25,
    ),
    MenuItem(
      id: 'de1',
      categoryId: 'desserts',
      name: 'Chocolate Brownie',
      price: 5.99,
    ),
    MenuItem(
      id: 'de2',
      categoryId: 'desserts',
      name: 'Ice Cream Sundae',
      price: 6.50,
    ),
  ];

  static List<MenuItem> itemsForCategory(String categoryId) {
    return items.where((item) => item.categoryId == categoryId).toList();
  }
}
