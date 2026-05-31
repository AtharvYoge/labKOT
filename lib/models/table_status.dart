import 'package:flutter/material.dart';

/// Full table lifecycle on the restaurant floor (synced via [OrderService]).
enum TableStatus {
  available,
  occupied,
  preparing,
  ready,
  dining,
  billing,
}

extension TableStatusX on TableStatus {
  String get label {
    switch (this) {
      case TableStatus.available:
        return 'Available';
      case TableStatus.occupied:
        return 'Occupied';
      case TableStatus.preparing:
        return 'Preparing';
      case TableStatus.ready:
        return 'Ready';
      case TableStatus.dining:
        return 'Dining';
      case TableStatus.billing:
        return 'Billing';
    }
  }

  Color get color {
    switch (this) {
      case TableStatus.available:
        return Colors.green;
      case TableStatus.occupied:
        return Colors.red;
      case TableStatus.preparing:
        return Colors.orange;
      case TableStatus.ready:
        return Colors.blue;
      case TableStatus.dining:
        return Colors.teal;
      case TableStatus.billing:
        return Colors.purple;
    }
  }

  /// True after kitchen hands off food — waiter/billing manage these states.
  bool get isPostKitchen =>
      this == TableStatus.dining || this == TableStatus.billing;
}
