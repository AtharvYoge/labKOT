import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:restaurant_pos/models/auth/staff_role.dart';
import 'package:restaurant_pos/services/auth/auth_guard.dart';
import 'package:restaurant_pos/services/auth/auth_session_service.dart';
import 'package:restaurant_pos/services/auth/staff_auth_service.dart';
import 'package:restaurant_pos/services/configuration/configuration_service.dart';
import 'package:restaurant_pos/services/order_service.dart';

import 'support/lan_harness.dart';
import 'support/test_database.dart';

void main() {
  setUpAll(() {
    configureTestDatabase();
    allowRealHttpClientsForTesting();
  });

  group('AuthGuard local edge', () {
    setUp(() async {
      await resetTestDatabase();
      AuthSessionService.instance.resetForTesting();
      await StaffAuthService.instance.resetForTesting();
      final boot =
          OrderService.local(enablePolling: false, resetOnStart: true);
      await boot.initialized;
      boot.dispose();
      await ConfigurationService.instance.initialize(isOwner: true);
    });

    tearDown(() async {
      await StaffAuthService.instance.resetForTesting();
      AuthSessionService.instance.resetForTesting();
    });

    test('requireLocal is open when staffAuth is off', () {
      expect(AuthGuard.enabled, isFalse);
      expect(
        () => AuthGuard.requireLocal(StaffPermission.completePayment),
        returnsNormally,
      );
    });

    test('requireLocal denies unsigned staff when flag is on', () async {
      await ConfigurationService.instance.updateFeatures(
        ConfigurationService.instance.features.withFlag('staffAuth', true),
      );
      AuthSessionService.instance.clear();
      expect(AuthGuard.enabled, isTrue);
      expect(
        () => AuthGuard.requireLocal(StaffPermission.completePayment),
        throwsA(isA<AuthDenied>()),
      );
    });

    test('requireLocal follows cashier vs waiter permissions', () async {
      await ConfigurationService.instance.updateFeatures(
        ConfigurationService.instance.features.withFlag('staffAuth', true),
      );
      await StaffAuthService.instance.ensureBootstrapOwner(pin: '1234');
      await StaffAuthService.instance.createUser(
        displayName: 'Waiter Ana',
        role: StaffRole.waiter,
        pin: '2222',
      );
      await StaffAuthService.instance.logout();
      await StaffAuthService.instance.loginWithPin(pin: '2222');
      expect(
        () => AuthGuard.requireLocal(StaffPermission.createOrder),
        returnsNormally,
      );
      expect(
        () => AuthGuard.requireLocal(StaffPermission.completePayment),
        throwsA(isA<AuthDenied>()),
      );
    });
  });

  group('LAN /api/auth and mutation guards', () {
    late LanHarness lan;

    setUp(() async {
      lan = await bootLanHarness();
    });

    tearDown(() async {
      await lan.dispose();
    });

    test('GET /api/auth/me is anonymous when staffAuth is off', () async {
      final response = await http.get(lan.uri('/api/auth/me'));
      expect(response.statusCode, 200);
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      expect(body['staffAuth'], isFalse);
      expect(body['anonymous'], isTrue);
    });

    test('mutations stay open without a token when staffAuth is off', () async {
      final response = await http.post(
        lan.uri('/api/orders'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'tableNumber': 1,
          'items': [
            {'name': 'Tea', 'quantity': 1, 'unitPrice': 40},
          ],
        }),
      );
      expect(response.statusCode, 200);
      expect(lan.master.orders, hasLength(1));
    });

    test('staffAuth on: login, me, and permission-gated payment', () async {
      await ConfigurationService.instance.updateFeatures(
        ConfigurationService.instance.features.withFlag('staffAuth', true),
      );
      await StaffAuthService.instance.ensureBootstrapOwner(pin: '1234');
      await StaffAuthService.instance.createUser(
        displayName: 'Waiter',
        role: StaffRole.waiter,
        pin: '2222',
      );
      AuthSessionService.instance.clear();

      final denied = await http.post(
        lan.uri('/api/orders'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'tableNumber': 2,
          'items': [
            {'name': 'Tea', 'quantity': 1, 'unitPrice': 40},
          ],
        }),
      );
      expect(denied.statusCode, 401);

      final badLogin = await http.post(
        lan.uri('/api/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'pin': '0000'}),
      );
      expect(badLogin.statusCode, 401);

      final waiterLogin = await http.post(
        lan.uri('/api/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'pin': '2222',
          'appFlavor': 'waiter',
          'deviceLabel': 'lan-test',
        }),
      );
      expect(waiterLogin.statusCode, 200);
      final waiterSession =
          jsonDecode(waiterLogin.body) as Map<String, dynamic>;
      final waiterToken = waiterSession['token'] as String;
      expect(waiterToken, isNotEmpty);

      final me = await http.get(
        lan.uri('/api/auth/me'),
        headers: {'Authorization': 'Bearer $waiterToken'},
      );
      expect(me.statusCode, 200);
      final meBody = jsonDecode(me.body) as Map<String, dynamic>;
      expect(meBody['staffAuth'], isTrue);
      expect(meBody['user']['role'], StaffRole.waiter.storageValue);

      final created = await http.post(
        lan.uri('/api/orders'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $waiterToken',
        },
        body: jsonEncode({
          'tableNumber': 2,
          'items': [
            {'name': 'Tea', 'quantity': 1, 'unitPrice': 40},
          ],
        }),
      );
      expect(created.statusCode, 200);

      final payDenied = await http.post(
        lan.uri('/api/tables/2/complete-payment'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $waiterToken',
        },
        body: jsonEncode({'paymentMethod': 'cash'}),
      );
      expect(payDenied.statusCode, 401);

      final headerAlt = await http.get(
        lan.uri('/api/auth/me'),
        headers: {AuthGuard.sessionHeader: waiterToken},
      );
      expect(headerAlt.statusCode, 200);

      await http.post(
        lan.uri('/api/auth/logout'),
        headers: {'Authorization': 'Bearer $waiterToken'},
      );
      final afterLogout = await http.get(
        lan.uri('/api/auth/me'),
        headers: {'Authorization': 'Bearer $waiterToken'},
      );
      expect(afterLogout.statusCode, 401);
    });
  });

  group('StaffAuthGate session gate', () {
    setUp(() async {
      await resetTestDatabase();
      AuthSessionService.instance.resetForTesting();
      await StaffAuthService.instance.resetForTesting();
      final boot =
          OrderService.local(enablePolling: false, resetOnStart: true);
      await boot.initialized;
      boot.dispose();
      ConfigurationService.resetInstanceForTesting();
      await ConfigurationService.instance.initialize(isOwner: true);
    });

    tearDown(() async {
      await StaffAuthService.instance.resetForTesting();
      AuthSessionService.instance.resetForTesting();
    });

    test('flag off leaves the session open', () {
      expect(AuthSessionService.instance.staffAuthEnabled, isFalse);
      expect(AuthSessionService.instance.needsLogin, isFalse);
    });

    test('flag on blocks until a valid PIN session exists', () async {
      await ConfigurationService.instance.updateFeatures(
        ConfigurationService.instance.features.withFlag('staffAuth', true),
      );
      await StaffAuthService.instance.ensureBootstrapOwner(pin: '1234');
      AuthSessionService.instance.clear();
      expect(AuthSessionService.instance.needsLogin, isTrue);

      await expectLater(
        StaffAuthService.instance.loginWithPin(
          pin: '0000',
          appFlavor: 'counter',
        ),
        throwsA(isA<StateError>()),
      );
      expect(AuthSessionService.instance.needsLogin, isTrue);

      await StaffAuthService.instance.loginWithPin(
        pin: '1234',
        appFlavor: 'counter',
      );
      expect(AuthSessionService.instance.isSignedIn, isTrue);
      expect(AuthSessionService.instance.needsLogin, isFalse);
    });
  });
}
