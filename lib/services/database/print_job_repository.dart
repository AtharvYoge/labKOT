import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../models/printing/kitchen_print_job.dart';
import '../../models/printing/print_history_entry.dart';
import 'database_service.dart';

/// SQLite persistence for kitchen print jobs and searchable print history.
///
/// Does not own layout or adapters — [KitchenPrintService] /
/// [PrintHistoryService] still enqueue, encode, and deliver.
class PrintJobRepository {
  Future<DatabaseExecutor?> _dbOrNull() async {
    final service = DatabaseService.instance;
    if (!service.canPersistPrintJobs) {
      return null;
    }
    try {
      return await service.database;
    } catch (_) {
      return null;
    }
  }

  Future<void> upsertKitchenJob(KitchenPrintJob job) async {
    final db = await _dbOrNull();
    if (db == null) return;
    final map = job.toMap();
    map['items_json'] = _encodeItems(map['items_json']);
    await db.insert(
      'kitchen_print_jobs',
      Map<String, Object?>.from(map),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<KitchenPrintJob>> loadKitchenJobs() async {
    final db = await _dbOrNull();
    if (db == null) return const [];
    final rows = await db.query(
      'kitchen_print_jobs',
      orderBy: 'created_at DESC',
    );
    return [
      for (final row in rows) KitchenPrintJob.fromMap(_decodeRow(row)),
    ];
  }

  Future<void> upsertHistoryEntry(PrintHistoryEntry entry) async {
    final db = await _dbOrNull();
    if (db == null) return;
    final map = entry.toMap();
    map['items_json'] = _encodeItems(map['items_json']);
    map['is_reprint'] = entry.isReprint ? 1 : 0;
    await db.insert(
      'print_history',
      Map<String, Object?>.from(map),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<PrintHistoryEntry>> loadHistory({int limit = 200}) async {
    final db = await _dbOrNull();
    if (db == null) return const [];
    final rows = await db.query(
      'print_history',
      orderBy: 'created_at DESC',
      limit: limit,
    );
    return [
      for (final row in rows) PrintHistoryEntry.fromMap(_decodeRow(row)),
    ];
  }

  Future<void> trimHistory({required int keep}) async {
    final db = await _dbOrNull();
    if (db == null) return;
    await db.rawDelete(
      '''
DELETE FROM print_history WHERE entry_id NOT IN (
  SELECT entry_id FROM print_history ORDER BY created_at DESC LIMIT ?
)
''',
      [keep],
    );
  }

  String? _encodeItems(Object? raw) {
    if (raw == null) return null;
    return jsonEncode(raw);
  }

  Map<String, dynamic> _decodeRow(Map<String, Object?> row) {
    final out = Map<String, dynamic>.from(row);
    final items = out['items_json'];
    if (items is String && items.isNotEmpty) {
      final decoded = jsonDecode(items);
      if (decoded is List) out['items_json'] = decoded;
    }
    return out;
  }
}
