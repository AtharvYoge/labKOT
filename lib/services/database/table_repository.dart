import 'package:sqflite/sqflite.dart';

import '../../data/default_tables_data.dart';
import '../../models/restaurant_table.dart';
import '../../models/table_status.dart';
import 'database_service.dart';

/// Handles all table reads/writes in SQLite.
class TableRepository {
  Future<DatabaseExecutor> _executor([DatabaseExecutor? executor]) async {
    return executor ?? await DatabaseService.instance.database;
  }

  Future<void> ensureDefaultTables() async {
    final db = await DatabaseService.instance.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM restaurant_tables',
    );
    final count = (result.first['c'] as int?) ?? 0;
    if (count > 0) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    final batch = db.batch();
    for (final table in DefaultTablesData.tables) {
      batch.insert('restaurant_tables', {
        'table_number': table.number,
        'table_id': table.id,
        'seats': table.seats,
        'status': table.status.name,
        'waiter_id': 'waiter-1',
        'updated_at': now,
      });
    }
    await batch.commit(noResult: true);
  }

  Future<List<RestaurantTable>> fetchTables({
    DatabaseExecutor? executor,
  }) async {
    final db = await _executor(executor);
    final rows = await db.query(
      'restaurant_tables',
      orderBy: 'table_number ASC',
    );
    return rows
        .map(
          (row) => RestaurantTable(
            id: row['table_id'] as int,
            number: row['table_number'] as int,
            seats: row['seats'] as int,
            status: TableStatus.values.byName(row['status'] as String),
          ),
        )
        .toList();
  }

  /// Single-table status read for payment guards (use inside a transaction).
  Future<TableStatus?> fetchTableStatus(
    int tableNumber, {
    DatabaseExecutor? executor,
  }) async {
    final db = await _executor(executor);
    final rows = await db.query(
      'restaurant_tables',
      columns: ['status'],
      where: 'table_number = ?',
      whereArgs: [tableNumber],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return TableStatus.values.byName(rows.first['status'] as String);
  }

  Future<void> updateTableStatus(
    int tableNumber,
    TableStatus status, {
    DatabaseExecutor? executor,
  }) async {
    final db = await _executor(executor);
    await db.update(
      'restaurant_tables',
      {
        'status': status.name,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'table_number = ?',
      whereArgs: [tableNumber],
    );
  }

  Future<List<RestaurantTable>> fetchTablesForWaiter(String waiterId) async {
    final db = await DatabaseService.instance.database;
    final rows = await db.query(
      'restaurant_tables',
      where: 'waiter_id = ?',
      whereArgs: [waiterId],
      orderBy: 'table_number ASC',
    );
    return rows
        .map(
          (row) => RestaurantTable(
            id: row['table_id'] as int,
            number: row['table_number'] as int,
            seats: row['seats'] as int,
            status: TableStatus.values.byName(row['status'] as String),
          ),
        )
        .toList();
  }
}
