import 'package:flutter/material.dart';

/// Lifecycle of an order from kitchen queue through served to the table.
enum OrderStatus {
  newOrder,
  preparing,
  ready,
  served,
}

/// Readable labels and colors for UI (kitchen dashboard, billing, receipts).
extension OrderStatusX on OrderStatus {
  /// Short text for badges and buttons, e.g. "Preparing".
  String get label {
    switch (this) {
      case OrderStatus.newOrder:
        return 'New';
      case OrderStatus.preparing:
        return 'Preparing';
      case OrderStatus.ready:
        return 'Ready';
      case OrderStatus.served:
        return 'Served';
    }
  }

  /// Color-coded status for cards and chips.
  Color get color {
    switch (this) {
      case OrderStatus.newOrder:
        return Colors.blue;
      case OrderStatus.preparing:
        return Colors.orange;
      case OrderStatus.ready:
        return Colors.green;
      case OrderStatus.served:
        return Colors.blueGrey;
    }
  }

  /// Lower number = shown first on kitchen lists (active orders before served).
  int get sortPriority {
    switch (this) {
      case OrderStatus.newOrder:
        return 0;
      case OrderStatus.preparing:
        return 1;
      case OrderStatus.ready:
        return 2;
      case OrderStatus.served:
        return 3;
    }
  }
}
