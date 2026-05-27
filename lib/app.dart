import 'package:flutter/material.dart';

import 'providers/order_provider.dart';
import 'screens/tables/tables_screen.dart';
import 'services/order_service.dart';

/// Root widget: creates shared services and starts on the tables (waiter) screen.
class RestaurantPosApp extends StatefulWidget {
  const RestaurantPosApp({super.key});

  @override
  State<RestaurantPosApp> createState() => _RestaurantPosAppState();
}

class _RestaurantPosAppState extends State<RestaurantPosApp> {
  final OrderService _orderService = OrderService();

  @override
  void dispose() {
    _orderService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return OrderProvider(
      orderService: _orderService,
      child: MaterialApp(
        title: 'Restaurant POS',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
          useMaterial3: true,
        ),
        home: const TablesScreen(),
      ),
    );
  }
}
