import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:restaurant_pos/models/order_item.dart';
import 'package:restaurant_pos/models/order_status.dart';
import 'package:restaurant_pos/models/table_status.dart';
import 'package:restaurant_pos/services/configuration/configuration_service.dart';
import 'package:restaurant_pos/services/database/sale_repository.dart';
import 'package:restaurant_pos/services/network/local_server_service.dart';
import 'package:restaurant_pos/services/network/server_config.dart';
import 'package:restaurant_pos/services/order_service.dart';
import 'package:restaurant_pos/models/sale.dart';

import 'support/async_until.dart';
import 'support/lan_harness.dart';
import 'support/test_database.dart';

void main() {
  setUpAll(() {
    configureTestDatabase();
    allowRealHttpClientsForTesting();
  });

  group('LAN master ↔ waiter ↔ kitchen', () {
    late LanHarness lan;

    setUp(() async {
      lan = await bootLanHarness();
    });

    tearDown(() async {
      await lan.dispose();
    });

    test('waiter HTTP order appears on kitchen via WebSocket', () async {
      final waiter = await lan.startClient();
      final kitchen = await lan.startClient(syncConfiguration: false);

      await waiter.addOrder(
        tableNumber: 3,
        items: const [OrderItem(name: 'Dosa', quantity: 1, unitPrice: 80)],
        notes: 'No chutney',
      );

      await waitUntil(
        () => kitchen.orders.any((o) => o.tableNumber == 3),
        message: 'Kitchen did not receive LAN order',
      );
      expect(lan.master.orders, hasLength(1));
      expect(waiter.orders, hasLength(1));
      expect(kitchen.orders.single.notes, 'No chutney');
      expect(lan.master.statusForTable(3), TableStatus.occupied);
    });

    test('configuration HTTP snapshot follows Studio save', () async {
      await ConfigurationService.instance.updateRestaurant(
        ConfigurationService.instance.restaurant.copyWith(
          name: 'Harbor Kitchen',
          taxPercent: 18,
        ),
      );
      final response = await http.get(lan.uri('/api/configuration'));
      expect(response.statusCode, 200);
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      expect(body['restaurant']['name'], 'Harbor Kitchen');
      expect((body['restaurant']['taxPercent'] as num).toDouble(), 18);

      final version = await http.get(lan.uri('/api/configuration/version'));
      final versionBody = jsonDecode(version.body) as Map<String, dynamic>;
      expect(
        versionBody['configurationVersion'],
        ConfigurationService.instance.configurationVersion,
      );
    });

    test('WebSocket reconnect restores live updates after server bounce',
        () async {
      final waiter = await lan.startClient();
      await waiter.addOrder(
        tableNumber: 2,
        items: const [OrderItem(name: 'Tea', quantity: 1, unitPrice: 40)],
      );
      await waitUntil(
        () => waiter.orders.isNotEmpty,
        message: 'Waiter did not see its own order after HTTP addOrder',
      );

      await lan.restartServer();
      await waitUntil(
        () => LocalServerService.instance.isRunning,
        timeout: const Duration(seconds: 4),
      );

      await lan.master.addOrder(
        tableNumber: 6,
        items: const [OrderItem(name: 'Idli', quantity: 2, unitPrice: 30)],
      );
      await waitUntil(
        () => waiter.orders.any((o) => o.tableNumber == 6),
        timeout: const Duration(seconds: 12),
        message: 'Waiter did not resync after WebSocket reconnect',
      );
      expect(waiter.orders.length, greaterThanOrEqualTo(2));
    });

    test('end-to-end floor: send → cook → deliver → bill → pay', () async {
      final waiter = await lan.startClient();
      final kitchen = await lan.startClient(syncConfiguration: false);

      await waiter.addOrder(
        tableNumber: 4,
        items: const [
          OrderItem(name: 'Thali', quantity: 1, unitPrice: 180),
          OrderItem(name: 'Lassi', quantity: 1, unitPrice: 40),
        ],
      );
      await waitUntil(
        () => kitchen.orders.isNotEmpty,
        message: 'Kitchen never received the sent order',
      );

      final orderId = kitchen.orders.single.orderId;
      await kitchen.updateKitchenStatus(orderId, OrderStatus.preparing);
      await waitUntil(
        () => lan.master.orders.single.orderStatus == OrderStatus.preparing,
        message: 'Master did not apply preparing',
      );
      await kitchen.updateKitchenStatus(orderId, OrderStatus.ready);
      await waitUntil(
        () =>
            lan.master.statusForTable(4) == TableStatus.ready &&
            waiter.statusForTable(4) == TableStatus.ready,
        message: 'Table 4 never became ready on master and waiter',
      );

      await waiter.markFoodDelivered(4);
      await waitUntil(
        () => lan.master.statusForTable(4) == TableStatus.dining,
        message: 'Master did not enter dining after food delivered',
      );
      await waitUntil(
        () => waiter.statusForTable(4) == TableStatus.dining,
        message: 'Waiter did not observe dining',
      );
      await waiter.markBillRequested(4);
      await waitUntil(
        () => lan.master.statusForTable(4) == TableStatus.billing,
        message: 'Master did not enter billing',
      );

      await lan.master.completePayment(4, paymentMethod: 'upi');
      await waitUntil(
        () => waiter.statusForTable(4) == TableStatus.available,
        message: 'Waiter did not observe paid table',
      );
      expect(kitchen.orders, isEmpty);
      expect(lan.master.orders, isEmpty);

      final sales = await SaleRepository().fetchSalesForDate(
        Sale.formatPaidDate(DateTime.now()),
      );
      expect(sales.where((s) => s.tableNumber == 4), hasLength(1));
      expect(sales.last.subtotal, 220);
    });
  });

  group('Client reconnect cancellation', () {
    test('dispose stops connect retry when master is down', () async {
      await resetTestDatabase();
      final probe = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final deadPort = probe.port;
      await probe.close();
      ServerConfig.configureHost('127.0.0.1', portOverride: deadPort);

      final client = OrderService.client(
        host: '127.0.0.1',
        port: deadPort,
      );
      await Future<void>.delayed(const Duration(milliseconds: 150));
      client.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 2500));
      ServerConfig.resetOverridesForTesting();
    });
  });
}
