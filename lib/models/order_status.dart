import 'package:flutter/material.dart';

enum OrderStatus {
  newOrder,
  preparing,
  ready,
}

extension OrderStatusX on OrderStatus {
  String get label {
    switch (this) {
      case OrderStatus.newOrder:
        return 'New';
      case OrderStatus.preparing:
        return 'Preparing';
      case OrderStatus.ready:
        return 'Ready';
    }
  }

  Color get color {
    switch (this) {
      case OrderStatus.newOrder:
        return Colors.blue;
      case OrderStatus.preparing:
        return Colors.orange;
      case OrderStatus.ready:
        return Colors.green;
    }
  }

  int get sortPriority {
    switch (this) {
      case OrderStatus.newOrder:
        return 0;
      case OrderStatus.preparing:
        return 1;
      case OrderStatus.ready:
        return 2;
    }
  }
}
