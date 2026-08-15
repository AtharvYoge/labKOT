import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:restaurant_pos/services/database/database_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  Future<String> tempDbPath(String prefix) async {
    final dir = await Directory.systemTemp.createTemp(prefix);
    addTearDown(() async {
      await dir.delete(recursive: true);
    });
    return p.join(dir.path, 'migrate.db');
  }

  Future<Set<String>> tableNames(Database db) async {
    final rows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table'",
    );
    return rows.map((r) => r['name'] as String).toSet();
  }

  Future<Set<String>> columnNames(Database db, String table) async {
    final rows = await db.rawQuery('PRAGMA table_info($table)');
    return rows.map((r) => r['name'] as String).toSet();
  }

  group('Chained schema upgrades', () {
    test('v1 → current preserves operational rows and adds every table',
        () async {
      final path = await tempDbPath('labkot_chain_v1_');

      final v1 = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) async {
            await DatabaseService.createV1OperationalSchema(db);
          },
        ),
      );
      await v1.insert('restaurant_tables', {
        'table_number': 1,
        'table_id': 1,
        'seats': 4,
        'status': 'available',
        'waiter_id': 'waiter-1',
        'updated_at': 1,
      });
      await v1.insert('orders', {
        'order_id': 'keep-me',
        'table_number': 1,
        'notes': null,
        'order_status': 'newOrder',
        'created_at': 1,
        'ready_at': null,
        'dining_started_at': null,
        'bill_requested_at': null,
        'updated_at': 1,
      });
      await v1.insert('order_items', {
        'order_id': 'keep-me',
        'menu_item_id': 'tea',
        'name': 'Tea',
        'quantity': 1,
        'unit_price': 20,
      });
      await v1.close();

      final current = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: DatabaseService.dbVersion,
          onUpgrade: (db, oldVersion, newVersion) async {
            await DatabaseService.applyUpgrades(
              db,
              oldVersion: oldVersion,
              newVersion: newVersion,
            );
          },
        ),
      );

      final names = await tableNames(current);
      expect(names, containsAll([
        'orders',
        'order_items',
        'sales',
        'sale_items',
        'configuration_meta',
        'configuration_sections',
        'cloud_backup_outbox',
        'cloud_backup_meta',
        'staff_users',
        'staff_sessions',
        'kitchen_print_jobs',
        'print_history',
      ]));

      final orderCols = await columnNames(current, 'order_items');
      expect(orderCols, containsAll(['category_id', 'course_id']));

      final metaCols = await columnNames(current, 'configuration_meta');
      expect(
        metaCols,
        containsAll([
          'location_id',
          'brand_configuration_version',
          'location_configuration_version',
        ]),
      );

      final orders = await current.query('orders');
      expect(orders, hasLength(1));
      expect(orders.first['order_id'], 'keep-me');
      final items = await current.query('order_items');
      expect(items, hasLength(1));
      expect(items.first['name'], 'Tea');
      final tables = await current.query('restaurant_tables');
      expect(tables, hasLength(1));

      await current.close();
    });

    test('v3 → v4 adds order_items.category_id without wipe', () async {
      final path = await tempDbPath('labkot_chain_v3_');
      final v3 = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 3,
          onCreate: (db, version) async {
            await DatabaseService.createV1OperationalSchema(db);
            await DatabaseService.applyUpgrades(
              db,
              oldVersion: 1,
              newVersion: 3,
            );
          },
        ),
      );
      await v3.insert('order_items', {
        'order_id': 'o1',
        'name': 'Rice',
        'quantity': 1,
        'unit_price': 40,
      });
      await v3.close();

      final v4 = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 4,
          onUpgrade: (db, oldVersion, newVersion) async {
            await DatabaseService.applyUpgrades(
              db,
              oldVersion: oldVersion,
              newVersion: newVersion,
            );
          },
        ),
      );
      expect(await columnNames(v4, 'order_items'), contains('category_id'));
      final rows = await v4.query('order_items');
      expect(rows.first['name'], 'Rice');
      expect(rows.first['category_id'], isNull);
      await v4.close();
    });

    test('v4 → v5 adds order_items.course_id without wipe', () async {
      final path = await tempDbPath('labkot_chain_v4_');
      final v4 = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 4,
          onCreate: (db, version) async {
            await DatabaseService.createV1OperationalSchema(db);
            await DatabaseService.applyUpgrades(
              db,
              oldVersion: 1,
              newVersion: 4,
            );
          },
        ),
      );
      await v4.insert('order_items', {
        'order_id': 'o1',
        'name': 'Dal',
        'quantity': 1,
        'unit_price': 50,
        'category_id': 'mains',
      });
      await v4.close();

      final v5 = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 5,
          onUpgrade: (db, oldVersion, newVersion) async {
            await DatabaseService.applyUpgrades(
              db,
              oldVersion: oldVersion,
              newVersion: newVersion,
            );
          },
        ),
      );
      final cols = await columnNames(v5, 'order_items');
      expect(cols, containsAll(['category_id', 'course_id']));
      final rows = await v5.query('order_items');
      expect(rows.first['name'], 'Dal');
      expect(rows.first['category_id'], 'mains');
      expect(rows.first['course_id'], isNull);
      await v5.close();
    });

    test('v5 → v6 adds cloud backup tables without wipe', () async {
      final path = await tempDbPath('labkot_chain_v5_');
      final v5 = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 5,
          onCreate: (db, version) async {
            await DatabaseService.createV1OperationalSchema(db);
            await DatabaseService.applyUpgrades(
              db,
              oldVersion: 1,
              newVersion: 5,
            );
          },
        ),
      );
      await v5.insert('orders', {
        'order_id': 'keep-cloud',
        'table_number': 1,
        'notes': null,
        'order_status': 'newOrder',
        'created_at': 1,
        'ready_at': null,
        'dining_started_at': null,
        'bill_requested_at': null,
        'updated_at': 1,
      });
      await v5.close();

      final v6 = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 6,
          onUpgrade: (db, oldVersion, newVersion) async {
            await DatabaseService.applyUpgrades(
              db,
              oldVersion: oldVersion,
              newVersion: newVersion,
            );
          },
        ),
      );
      final names = await tableNames(v6);
      expect(names, containsAll(['cloud_backup_outbox', 'cloud_backup_meta']));
      final orders = await v6.query('orders');
      expect(orders.first['order_id'], 'keep-cloud');
      await v6.close();
    });
  });
}
