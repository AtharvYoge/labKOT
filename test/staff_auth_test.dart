import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:restaurant_pos/models/auth/staff_role.dart';
import 'package:restaurant_pos/models/configuration/configuration_snapshot.dart';
import 'package:restaurant_pos/models/counter/counter_nav_destination.dart';
import 'package:restaurant_pos/services/auth/auth_session_service.dart';
import 'package:restaurant_pos/services/auth/pin_hasher.dart';
import 'package:restaurant_pos/services/auth/staff_auth_service.dart';
import 'package:restaurant_pos/services/configuration/configuration_service.dart';
import 'package:restaurant_pos/services/database/database_service.dart';
import 'package:restaurant_pos/services/order_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/test_database.dart';

void main() {
  group('PinHasher', () {
    test('hash is deterministic and salt-sensitive', () {
      final salt = PinHasher.newSalt();
      final a = PinHasher.hashPin('1234', salt);
      final b = PinHasher.hashPin('1234', salt);
      final c = PinHasher.hashPin('1234', PinHasher.newSalt());
      expect(a, b);
      expect(a, isNot(c));
      expect(
        PinHasher.verifyPin(pin: '1234', salt: salt, expectedHash: a),
        isTrue,
      );
      expect(
        PinHasher.verifyPin(pin: '9999', salt: salt, expectedHash: a),
        isFalse,
      );
    });
  });

  group('StaffPermissionCatalog', () {
    test('owner has studio + payment; waiter does not', () {
      expect(
        StaffPermissionCatalog.allows(
          StaffRole.owner,
          StaffPermission.studioWrite,
        ),
        isTrue,
      );
      expect(
        StaffPermissionCatalog.allows(
          StaffRole.waiter,
          StaffPermission.completePayment,
        ),
        isFalse,
      );
      expect(
        StaffPermissionCatalog.allows(
          StaffRole.kitchen,
          StaffPermission.kitchenStatus,
        ),
        isTrue,
      );
      expect(
        StaffPermissionCatalog.allows(
          StaffRole.cashier,
          StaffPermission.completePayment,
        ),
        isTrue,
      );
    });
  });

  group('Feature flag staffAuth', () {
    test('defaults off', () {
      final features = ConfigurationSnapshot.defaults().features;
      expect(features.flags.containsKey('staffAuth'), isTrue);
      expect(features.isEnabled('staffAuth'), isFalse);
    });

    test('AuthSessionService allows everything when flag off', () {
      AuthSessionService.instance.resetForTesting();
      expect(AuthSessionService.instance.staffAuthEnabled, isFalse);
      expect(
        AuthSessionService.instance.allows(StaffPermission.completePayment),
        isTrue,
      );
      expect(AuthSessionService.instance.needsLogin, isFalse);
    });
  });

  group('Counter nav RBAC', () {
    test('studio hidden for cashier when permission callback denies', () {
      final features = ConfigurationSnapshot.defaults().features;
      final visible = CounterNavDestinationX.visibleFor(
        features,
        allowsPermission: (p) => p != StaffPermission.studioRead,
      );
      expect(visible, isNot(contains(CounterNavDestination.studio)));
      expect(visible, contains(CounterNavDestination.billing));
    });

    test('all destinations when allowsPermission omitted (flag-off path)', () {
      final features = ConfigurationSnapshot.defaults().features;
      final visible = CounterNavDestinationX.visibleFor(features);
      expect(visible, contains(CounterNavDestination.studio));
      expect(visible, contains(CounterNavDestination.sales));
    });
  });

  group('Schema migration v7 → v8', () {
    test('creates staff tables without wiping orders', () async {
      final dir = await Directory.systemTemp.createTemp('labkot_v8_');
      final path = p.join(dir.path, 'migrate.db');
      addTearDown(() async {
        await dir.delete(recursive: true);
      });

      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;

      final v7 = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 7,
          onCreate: (db, version) async {
            await DatabaseService.createV1OperationalSchema(db);
            await DatabaseService.createV2SalesLedgerSchema(db);
            await DatabaseService.createV3ConfigurationSchema(db);
            await DatabaseService.createV6CloudBackupSchema(db);
            await DatabaseService.createV7MultiLocationSchema(db);
          },
        ),
      );
      await v7.insert('orders', {
        'order_id': 'keep-auth',
        'table_number': 1,
        'notes': null,
        'order_status': 'newOrder',
        'created_at': 1,
        'ready_at': null,
        'dining_started_at': null,
        'bill_requested_at': null,
        'updated_at': 1,
      });
      await v7.close();

      final v8 = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 8,
          onUpgrade: (db, oldVersion, newVersion) async {
            if (oldVersion < 8) {
              await DatabaseService.createV8StaffAuthSchema(db);
            }
          },
        ),
      );
      final tables = await v8.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table'",
      );
      final names = tables.map((r) => r['name']).toSet();
      expect(names, contains('staff_users'));
      expect(names, contains('staff_sessions'));
      final orders = await v8.query('orders');
      expect(orders.first['order_id'], 'keep-auth');
      await v8.close();
    });
  });

  group('StaffAuthService local login', () {
    setUpAll(configureTestDatabase);

    setUp(() async {
      await resetTestDatabase();
      final service =
          OrderService.local(enablePolling: false, resetOnStart: true);
      await service.initialized;
      service.dispose();
      ConfigurationService.resetInstanceForTesting();
      AuthSessionService.instance.resetForTesting();
      await ConfigurationService.instance.initialize(isOwner: true);
    });

    tearDown(() async {
      await StaffAuthService.instance.resetForTesting();
      AuthSessionService.instance.resetForTesting();
      ConfigurationService.resetInstanceForTesting();
    });

    test('bootstrap owner + PIN login creates session', () async {
      await StaffAuthService.instance.ensureBootstrapOwner(pin: '4321');
      final session = await StaffAuthService.instance.loginWithPin(
        pin: '4321',
        appFlavor: 'counter',
      );
      expect(session.role, StaffRole.owner);
      expect(AuthSessionService.instance.isSignedIn, isTrue);
      expect(
        AuthSessionService.instance.allows(StaffPermission.studioWrite),
        isTrue,
      );
    });

    test('invalid PIN throws', () async {
      await StaffAuthService.instance.ensureBootstrapOwner(pin: '1234');
      expect(
        () => StaffAuthService.instance.loginWithPin(pin: '0000'),
        throwsA(isA<StateError>()),
      );
    });

    test('when staffAuth on, allows follows role', () async {
      await ConfigurationService.instance.updateFeatures(
        ConfigurationService.instance.features.withFlag('staffAuth', true),
      );
      // Enabling the flag requires configWrite — still open until session
      // cleared; re-check after login as waiter-equivalent cashier.
      await StaffAuthService.instance.ensureBootstrapOwner(pin: '1234');
      await StaffAuthService.instance.createUser(
        displayName: 'Cash',
        role: StaffRole.cashier,
        pin: '5555',
      );
      await StaffAuthService.instance.logout();
      expect(AuthSessionService.instance.needsLogin, isTrue);
      expect(
        AuthSessionService.instance.allows(StaffPermission.studioWrite),
        isFalse,
      );

      await StaffAuthService.instance.loginWithPin(pin: '5555');
      expect(
        AuthSessionService.instance.allows(StaffPermission.completePayment),
        isTrue,
      );
      expect(
        AuthSessionService.instance.allows(StaffPermission.studioWrite),
        isFalse,
      );
    });
  });
}
