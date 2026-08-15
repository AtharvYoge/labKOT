import 'package:sqflite/sqflite.dart';

import 'database_service.dart';
import '../cloud/cloud_backup_models.dart';

/// Local outbox for optional cloud backup — SQLite remains source of truth.
class CloudBackupOutboxRepository {
  Future<DatabaseExecutor> _executor([DatabaseExecutor? executor]) async {
    return executor ?? await DatabaseService.instance.database;
  }

  Future<void> enqueue({
    required String id,
    required String kind,
    required String payloadJson,
    String? payloadHash,
    DatabaseExecutor? executor,
  }) async {
    final db = await _executor(executor);
    await db.insert(
      'cloud_backup_outbox',
      {
        'id': id,
        'kind': kind,
        'payload_json': payloadJson,
        'payload_hash': payloadHash ?? _hash(payloadJson),
        'created_at': DateTime.now().millisecondsSinceEpoch,
        'attempts': 0,
        'last_error': null,
        'acked_at': null,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<CloudBackupOutboxRow>> fetchPending({int limit = 50}) async {
    final db = await DatabaseService.instance.database;
    final rows = await db.query(
      'cloud_backup_outbox',
      where: 'acked_at IS NULL',
      orderBy: 'created_at ASC',
      limit: limit,
    );
    return rows.map(_fromRow).toList();
  }

  Future<int> countPending() async {
    final db = await DatabaseService.instance.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM cloud_backup_outbox WHERE acked_at IS NULL',
    );
    return (result.first['c'] as int?) ?? 0;
  }

  Future<void> markAcked(String id) async {
    final db = await DatabaseService.instance.database;
    await db.update(
      'cloud_backup_outbox',
      {
        'acked_at': DateTime.now().millisecondsSinceEpoch,
        'last_error': null,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> markFailed(String id, String error) async {
    final db = await DatabaseService.instance.database;
    await db.rawUpdate(
      '''
UPDATE cloud_backup_outbox
SET attempts = attempts + 1, last_error = ?
WHERE id = ?
''',
      [error, id],
    );
  }

  Future<CloudBackupMeta> readMeta() async {
    final db = await DatabaseService.instance.database;
    final rows = await db.query('cloud_backup_meta', limit: 1);
    if (rows.isEmpty) {
      return CloudBackupMeta(deviceId: _newDeviceId());
    }
    return CloudBackupMeta.fromMap(rows.first);
  }

  Future<CloudBackupMeta> ensureMeta({
    String? deviceId,
    String? endpointUrl,
  }) async {
    final current = await readMeta();
    final next = CloudBackupMeta(
      deviceId: deviceId?.trim().isNotEmpty == true
          ? deviceId!.trim()
          : current.deviceId,
      endpointUrl: endpointUrl ?? current.endpointUrl,
      lastSuccessAt: current.lastSuccessAt,
      lastConfigVersionUploaded: current.lastConfigVersionUploaded,
      lastError: current.lastError,
    );
    final db = await DatabaseService.instance.database;
    await db.insert(
      'cloud_backup_meta',
      next.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return next;
  }

  Future<void> recordSuccess({
    required int? configVersionUploaded,
  }) async {
    final meta = await ensureMeta();
    final db = await DatabaseService.instance.database;
    await db.insert(
      'cloud_backup_meta',
      meta
          .copyWith(
            lastSuccessAt: DateTime.now(),
            lastConfigVersionUploaded:
                configVersionUploaded ?? meta.lastConfigVersionUploaded,
            clearLastError: true,
          )
          .toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> recordFailure(String error) async {
    final meta = await ensureMeta();
    final db = await DatabaseService.instance.database;
    await db.insert(
      'cloud_backup_meta',
      meta.copyWith(lastError: error).toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  CloudBackupOutboxRow _fromRow(Map<String, Object?> row) {
    return CloudBackupOutboxRow(
      id: row['id'] as String,
      kind: row['kind'] as String,
      payloadJson: row['payload_json'] as String,
      payloadHash: row['payload_hash'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
      attempts: (row['attempts'] as int?) ?? 0,
      lastError: row['last_error'] as String?,
      ackedAt: row['acked_at'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(row['acked_at'] as int),
    );
  }

  static String _hash(String payload) =>
      payload.hashCode.toUnsigned(32).toRadixString(16);

  static String _newDeviceId() =>
      'device-${DateTime.now().microsecondsSinceEpoch}';
}

/// Persisted cloud backup cursor / identity (not Configuration section).
class CloudBackupMeta {
  const CloudBackupMeta({
    required this.deviceId,
    this.endpointUrl,
    this.lastSuccessAt,
    this.lastConfigVersionUploaded,
    this.lastError,
  });

  final String deviceId;
  final String? endpointUrl;
  final DateTime? lastSuccessAt;
  final int? lastConfigVersionUploaded;
  final String? lastError;

  bool get hasEndpoint =>
      endpointUrl != null && endpointUrl!.trim().isNotEmpty;

  CloudBackupMeta copyWith({
    String? deviceId,
    String? endpointUrl,
    DateTime? lastSuccessAt,
    int? lastConfigVersionUploaded,
    String? lastError,
    bool clearLastError = false,
    bool clearEndpoint = false,
  }) {
    return CloudBackupMeta(
      deviceId: deviceId ?? this.deviceId,
      endpointUrl: clearEndpoint ? null : (endpointUrl ?? this.endpointUrl),
      lastSuccessAt: lastSuccessAt ?? this.lastSuccessAt,
      lastConfigVersionUploaded:
          lastConfigVersionUploaded ?? this.lastConfigVersionUploaded,
      lastError: clearLastError ? null : (lastError ?? this.lastError),
    );
  }

  Map<String, Object?> toMap() => {
        'id': 1,
        'device_id': deviceId,
        'endpoint_url': endpointUrl,
        'last_success_at': lastSuccessAt?.millisecondsSinceEpoch,
        'last_config_version_uploaded': lastConfigVersionUploaded,
        'last_error': lastError,
      };

  factory CloudBackupMeta.fromMap(Map<String, Object?> row) {
    return CloudBackupMeta(
      deviceId: row['device_id'] as String? ?? 'device-unknown',
      endpointUrl: row['endpoint_url'] as String?,
      lastSuccessAt: row['last_success_at'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              row['last_success_at'] as int,
            ),
      lastConfigVersionUploaded:
          row['last_config_version_uploaded'] as int?,
      lastError: row['last_error'] as String?,
    );
  }
}
