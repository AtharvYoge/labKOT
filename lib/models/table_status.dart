import 'package:flutter/material.dart';

enum TableStatus {
  free,
  occupied,
  reserved,
}

extension TableStatusX on TableStatus {
  String get label {
    switch (this) {
      case TableStatus.free:
        return 'Free';
      case TableStatus.occupied:
        return 'Occupied';
      case TableStatus.reserved:
        return 'Reserved';
    }
  }

  Color get color {
    switch (this) {
      case TableStatus.free:
        return Colors.green;
      case TableStatus.occupied:
        return Colors.red;
      case TableStatus.reserved:
        return Colors.orange;
    }
  }
}
