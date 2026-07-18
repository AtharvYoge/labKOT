import 'package:flutter/material.dart';

import 'kitchen_app.dart';

/// Kitchen app entry point (separate from waiter and billing apps).
///
/// Use the same [ServerConfig] as the waiter app (see LAN_SETUP.md).
void main() {
  // ServerConfig.configureRestaurantLan('192.168.1.23');
  runApp(const KitchenApp());
}
