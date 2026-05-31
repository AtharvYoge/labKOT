import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Central SQLite connection for all app entry points.
///
/// Waiter, kitchen, and billing apps all read/write the same local DB file.
class DatabaseService {
  DatabaseService._();
  static final DatabaseService instance = DatabaseService._();
  static bool _ffiConfigured = false;

  static const _dbName = 'restaurant_pos.db';
  static const _dbVersion = 1;

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _open();
    return _db!;
  }

  Future<Database> _open() async {
    if (!kIsWeb &&
        (Platform.isMacOS || Platform.isLinux || Platform.isWindows) &&
        !_ffiConfigured) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      _ffiConfigured = true;
    }

    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, _dbName);

    return openDatabase(
      path,
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
CREATE TABLE restaurant_tables (
  table_number INTEGER PRIMARY KEY,
  table_id INTEGER NOT NULL,
  seats INTEGER NOT NULL,
  status TEXT NOT NULL,
  waiter_id TEXT NOT NULL,
  updated_at INTEGER NOT NULL
)
''');

        await db.execute('''
CREATE TABLE orders (
  order_id TEXT PRIMARY KEY,
  table_number INTEGER NOT NULL,
  notes TEXT,
  order_status TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  ready_at INTEGER,
  dining_started_at INTEGER,
  bill_requested_at INTEGER,
  updated_at INTEGER NOT NULL
)
''');

        await db.execute('''
CREATE TABLE order_items (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  order_id TEXT NOT NULL,
  menu_item_id TEXT,
  name TEXT NOT NULL,
  quantity INTEGER NOT NULL,
  unit_price REAL NOT NULL
)
''');

        await db.execute('''
CREATE TABLE billing_requests (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  order_id TEXT NOT NULL,
  table_number INTEGER NOT NULL,
  requested_at INTEGER NOT NULL,
  payment_method TEXT,
  paid_at INTEGER,
  status TEXT NOT NULL
)
''');
      },
    );
  }

  Future<void> clearAllData() async {
    final db = await database;
    await db.delete('billing_requests');
    await db.delete('order_items');
    await db.delete('orders');
    await db.delete('restaurant_tables');
  }
}
