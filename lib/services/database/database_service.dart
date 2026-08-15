import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../logging/counter_file_log.dart';
import '../network/network_sync_status.dart';
import '../windows/windows_counter_paths.dart';

/// Central SQLite connection for the billing master terminal.
///
/// Schema version history:
/// - v1: operational tables (tables, orders, order_items, billing_requests)
/// - v2: immutable financial ledger (`sales`, `sale_items`) + reporting indexes
/// - v3: restaurant configuration engine (`configuration_meta`, `configuration_sections`)
/// - v4: `order_items.category_id` for kitchen print routing
/// - v5: `order_items.course_id` for course-based kitchen tickets
/// - v6: optional cloud backup outbox + meta (offline-first uploads)
/// - v7: multi-location config meta (`location_id`, brand/location version cursors)
/// - v8: optional staff auth (`staff_users`, `staff_sessions`)
/// - v9: kitchen print jobs + print history (offline reprint / retry)
class DatabaseService {
  DatabaseService._();
  static final DatabaseService instance = DatabaseService._();
  static bool _ffiConfigured = false;

  static const _dbName = 'restaurant_pos.db';

  /// Current schema version. Bump with every migration.
  static const dbVersion = 9;

  /// When true, opens an in-memory DB (widget/unit tests under
  /// [TestWidgetsFlutterBinding] where file-backed open can hang).
  @visibleForTesting
  static bool useInMemoryForTests = false;

  Database? _db;
  String? _openedPath;

  bool get isOpen => _db != null;

  /// Absolute SQLite path after a successful open (null for in-memory tests).
  String? get openedPath => _openedPath;

  /// Print jobs persist only when SQLite is already open, or tests use memory.
  bool get canPersistPrintJobs => isOpen || useInMemoryForTests;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _open();
    return _db!;
  }

  Future<Database> _open() async {
    _ensureFfi();

    late final String path;
    File? windowsFile;
    try {
      if (useInMemoryForTests) {
        path = inMemoryDatabasePath;
      } else if (!kIsWeb && Platform.isWindows) {
        windowsFile = await WindowsCounterPaths.prepareDatabaseFile();
        path = windowsFile.path;
        CounterFileLog.info('Opening SQLite at $path');
      } else {
        path = p.join(await getDatabasesPath(), _dbName);
      }

      final db = await openDatabase(
        path,
        version: dbVersion,
        onCreate: (opened, version) async {
          await createV1OperationalSchema(opened);
          await applyUpgrades(opened, oldVersion: 1, newVersion: version);
        },
        onUpgrade: (opened, oldVersion, newVersion) async {
          await applyUpgrades(
            opened,
            oldVersion: oldVersion,
            newVersion: newVersion,
          );
        },
      );
      _openedPath = useInMemoryForTests ? null : path;
      NetworkSyncStatus.instance.setDatabaseOpen(true);
      if (windowsFile != null) {
        unawaited(_backupWindowsDb(windowsFile));
      }
      return db;
    } catch (e) {
      NetworkSyncStatus.instance.setDatabaseOpen(false);
      CounterFileLog.error(
        'Database initialization failed — existing file was not deleted',
        error: e,
      );
      rethrow;
    }
  }

  Future<void> _backupWindowsDb(File source) async {
    try {
      await WindowsCounterPaths.writeDailyBackup(source);
    } catch (e) {
      CounterFileLog.error('Daily SQLite backup failed', error: e);
    }
  }

  static void _ensureFfi() {
    if (!kIsWeb &&
        (Platform.isMacOS || Platform.isLinux || Platform.isWindows) &&
        !_ffiConfigured) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      _ffiConfigured = true;
    }
  }

  /// Additive upgrades from [oldVersion] toward [newVersion] (no data wipe).
  ///
  /// Shared by [onCreate] (after v1) and [onUpgrade] so tests exercise the
  /// same production ladder.
  @visibleForTesting
  static Future<void> applyUpgrades(
    DatabaseExecutor db, {
    required int oldVersion,
    required int newVersion,
  }) async {
    if (oldVersion < 2 && newVersion >= 2) {
      await createV2SalesLedgerSchema(db);
    }
    if (oldVersion < 3 && newVersion >= 3) {
      await createV3ConfigurationSchema(db);
    }
    if (oldVersion < 4 && newVersion >= 4) {
      await createV4OrderItemCategorySchema(db);
    }
    if (oldVersion < 5 && newVersion >= 5) {
      await createV5OrderItemCourseSchema(db);
    }
    if (oldVersion < 6 && newVersion >= 6) {
      await createV6CloudBackupSchema(db);
    }
    if (oldVersion < 7 && newVersion >= 7) {
      await createV7MultiLocationSchema(db);
    }
    if (oldVersion < 8 && newVersion >= 8) {
      await createV8StaffAuthSchema(db);
    }
    if (oldVersion < 9 && newVersion >= 9) {
      await createV9PrintJobSchema(db);
    }
  }

  /// Operational schema introduced in version 1.
  @visibleForTesting
  static Future<void> createV1OperationalSchema(DatabaseExecutor db) async {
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
  }

  /// Financial ledger schema introduced in version 2.
  ///
  /// Safe to call from [onUpgrade]: only adds new tables/indexes.
  /// Does not modify or drop existing operational data.
  @visibleForTesting
  static Future<void> createV2SalesLedgerSchema(DatabaseExecutor db) async {
    await db.execute('''
CREATE TABLE sales (
  sale_id TEXT PRIMARY KEY,
  order_id TEXT,
  table_number INTEGER NOT NULL,
  paid_at INTEGER NOT NULL,
  paid_date TEXT NOT NULL,
  payment_method TEXT NOT NULL,
  subtotal REAL NOT NULL,
  tax_amount REAL NOT NULL,
  tax_rate REAL NOT NULL,
  grand_total REAL NOT NULL,
  item_count INTEGER NOT NULL,
  line_count INTEGER NOT NULL,
  currency_code TEXT NOT NULL DEFAULT 'INR',
  notes TEXT,
  status TEXT NOT NULL DEFAULT 'completed',
  discount_amount REAL NOT NULL DEFAULT 0,
  tip_amount REAL NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL
)
''');

    await db.execute('''
CREATE TABLE sale_items (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  sale_id TEXT NOT NULL,
  menu_item_id TEXT,
  name TEXT NOT NULL,
  quantity INTEGER NOT NULL,
  unit_price REAL NOT NULL,
  line_total REAL NOT NULL,
  FOREIGN KEY (sale_id) REFERENCES sales(sale_id)
)
''');

    await db.execute(
      'CREATE INDEX idx_sales_paid_at ON sales(paid_at)',
    );
    await db.execute(
      'CREATE INDEX idx_sales_paid_date ON sales(paid_date)',
    );
    await db.execute(
      'CREATE INDEX idx_sales_payment_method ON sales(payment_method)',
    );
    await db.execute(
      'CREATE INDEX idx_sale_items_sale_id ON sale_items(sale_id)',
    );
  }

  /// Configuration engine schema introduced in version 3.
  ///
  /// Additive only — does not modify operational or ledger tables.
  @visibleForTesting
  static Future<void> createV3ConfigurationSchema(DatabaseExecutor db) async {
    await db.execute('''
CREATE TABLE configuration_meta (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  configuration_version INTEGER NOT NULL DEFAULT 1,
  updated_at INTEGER NOT NULL,
  location_id TEXT,
  brand_configuration_version INTEGER,
  location_configuration_version INTEGER
)
''');

    await db.execute('''
CREATE TABLE configuration_sections (
  section_key TEXT PRIMARY KEY,
  payload_json TEXT NOT NULL,
  updated_at INTEGER NOT NULL
)
''');
  }

  /// Adds category routing column on order lines (version 4).
  @visibleForTesting
  static Future<void> createV4OrderItemCategorySchema(
    DatabaseExecutor db,
  ) async {
    await db.execute(
      'ALTER TABLE order_items ADD COLUMN category_id TEXT',
    );
  }

  /// Adds course column on order lines (version 5).
  @visibleForTesting
  static Future<void> createV5OrderItemCourseSchema(
    DatabaseExecutor db,
  ) async {
    await db.execute(
      'ALTER TABLE order_items ADD COLUMN course_id TEXT',
    );
  }

  /// Optional cloud backup outbox (version 6) — additive, offline-first.
  @visibleForTesting
  static Future<void> createV6CloudBackupSchema(DatabaseExecutor db) async {
    await db.execute('''
CREATE TABLE cloud_backup_outbox (
  id TEXT PRIMARY KEY,
  kind TEXT NOT NULL,
  payload_json TEXT NOT NULL,
  payload_hash TEXT,
  created_at INTEGER NOT NULL,
  attempts INTEGER NOT NULL DEFAULT 0,
  last_error TEXT,
  acked_at INTEGER
)
''');
    await db.execute(
      'CREATE INDEX idx_cloud_backup_outbox_pending '
      'ON cloud_backup_outbox(acked_at, created_at)',
    );
    await db.execute('''
CREATE TABLE cloud_backup_meta (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  device_id TEXT NOT NULL,
  endpoint_url TEXT,
  last_success_at INTEGER,
  last_config_version_uploaded INTEGER,
  last_error TEXT
)
''');
  }

  /// Multi-location configuration cursors (version 7) — additive only.
  ///
  /// Does not partition orders/tables; ops data stays site-local.
  @visibleForTesting
  static Future<void> createV7MultiLocationSchema(DatabaseExecutor db) async {
    await _addColumnIfMissing(
      db,
      table: 'configuration_meta',
      column: 'location_id',
      ddl: 'ALTER TABLE configuration_meta ADD COLUMN location_id TEXT',
    );
    await _addColumnIfMissing(
      db,
      table: 'configuration_meta',
      column: 'brand_configuration_version',
      ddl:
          'ALTER TABLE configuration_meta ADD COLUMN brand_configuration_version INTEGER',
    );
    await _addColumnIfMissing(
      db,
      table: 'configuration_meta',
      column: 'location_configuration_version',
      ddl:
          'ALTER TABLE configuration_meta ADD COLUMN location_configuration_version INTEGER',
    );
  }

  /// Optional staff auth tables (version 8) — additive, offline-first.
  ///
  /// Unused when feature flag `staffAuth` is off.
  @visibleForTesting
  static Future<void> createV8StaffAuthSchema(DatabaseExecutor db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS staff_users (
  user_id TEXT PRIMARY KEY,
  display_name TEXT NOT NULL,
  role TEXT NOT NULL,
  pin_hash TEXT NOT NULL,
  pin_salt TEXT NOT NULL,
  is_active INTEGER NOT NULL DEFAULT 1,
  created_at INTEGER,
  updated_at INTEGER
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS staff_sessions (
  session_id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL,
  device_label TEXT,
  app_flavor TEXT,
  role_snapshot TEXT NOT NULL,
  token_hash TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  expires_at INTEGER NOT NULL,
  revoked_at INTEGER,
  FOREIGN KEY (user_id) REFERENCES staff_users(user_id)
)
''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_staff_sessions_token '
      'ON staff_sessions(token_hash)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_staff_sessions_user '
      'ON staff_sessions(user_id, revoked_at)',
    );
  }

  /// Kitchen print queue + searchable print history (version 9).
  @visibleForTesting
  static Future<void> createV9PrintJobSchema(DatabaseExecutor db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS kitchen_print_jobs (
  job_id TEXT PRIMARY KEY,
  order_id TEXT NOT NULL,
  table_number INTEGER NOT NULL,
  created_at INTEGER NOT NULL,
  printer_id TEXT,
  station_id TEXT,
  course_id TEXT,
  course_label TEXT,
  ticket_kind TEXT NOT NULL,
  reason TEXT,
  items_json TEXT,
  status TEXT NOT NULL,
  attempts INTEGER NOT NULL DEFAULT 0,
  max_attempts INTEGER NOT NULL DEFAULT 3,
  last_error TEXT,
  text_preview TEXT,
  byte_count INTEGER
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS print_history (
  entry_id TEXT PRIMARY KEY,
  kind TEXT NOT NULL,
  source TEXT NOT NULL,
  status TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  completed_at INTEGER,
  order_id TEXT,
  table_number INTEGER,
  printer_id TEXT,
  printer_display_name TEXT,
  station_id TEXT,
  course_id TEXT,
  course_label TEXT,
  ticket_kind TEXT,
  reason TEXT,
  text_preview TEXT,
  byte_count INTEGER,
  last_error TEXT,
  attempts INTEGER NOT NULL DEFAULT 0,
  items_json TEXT,
  payment_method TEXT,
  gst_rate REAL,
  characters_per_line INTEGER,
  copy_kind TEXT,
  is_reprint INTEGER NOT NULL DEFAULT 0,
  reprinted_from_id TEXT
)
''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_kitchen_print_jobs_status '
      'ON kitchen_print_jobs(status, created_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_print_history_created '
      'ON print_history(created_at DESC)',
    );
  }

  static Future<void> _addColumnIfMissing(
    DatabaseExecutor db, {
    required String table,
    required String column,
    required String ddl,
  }) async {
    final rows = await db.rawQuery('PRAGMA table_info($table)');
    final exists = rows.any((row) => row['name'] == column);
    if (!exists) {
      await db.execute(ddl);
    }
  }

  Future<void> clearAllData() async {
    final db = await database;
    // Ledger tables exist only after schema v2.
    try {
      await db.delete('sale_items');
      await db.delete('sales');
    } catch (_) {
      // Ignore when upgrading mid-session or on unexpected schema.
    }
    try {
      await db.delete('configuration_sections');
      await db.delete('configuration_meta');
    } catch (_) {
      // Ignore when schema < v3.
    }
    try {
      await db.delete('cloud_backup_outbox');
      await db.delete('cloud_backup_meta');
    } catch (_) {
      // Ignore when schema < v6.
    }
    try {
      await db.delete('staff_sessions');
      await db.delete('staff_users');
    } catch (_) {
      // Ignore when schema < v8.
    }
    try {
      await db.delete('print_history');
      await db.delete('kitchen_print_jobs');
    } catch (_) {
      // Ignore when schema < v9.
    }
    await db.delete('billing_requests');
    await db.delete('order_items');
    await db.delete('orders');
    await db.delete('restaurant_tables');
  }

  /// Closes the shared connection (tests / migration isolation).
  @visibleForTesting
  Future<void> close() async {
    await _db?.close();
    _db = null;
    _openedPath = null;
    NetworkSyncStatus.instance.setDatabaseOpen(false);
  }
}
