import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../models/configuration/configuration_snapshot.dart';
import '../../models/sale.dart';
import '../configuration/configuration_service.dart';
import '../database/cloud_backup_outbox_repository.dart';
import '../network/network_debug_log.dart';
import 'cloud_backup_client.dart';
import 'cloud_backup_models.dart';

/// Optional cloud backup — master-only outbox with conflict-safe uploads.
///
/// Offline-first rules:
/// - Local SQLite remains source of truth
/// - Feature flag `cloudBackup` gates all network I/O
/// - Enqueue never blocks payment / Studio save
/// - Live orders are not backed up (LAN-owned floor queue)
class CloudBackupService extends ChangeNotifier {
  CloudBackupService({
    CloudBackupOutboxRepository? outbox,
    CloudBackupClient? client,
    ConfigurationService? configuration,
    this.flushInterval = const Duration(seconds: 30),
  })  : _outbox = outbox ?? CloudBackupOutboxRepository(),
        _clientOverride = client,
        _configuration = configuration ?? ConfigurationService.instance;

  static final CloudBackupService instance = CloudBackupService();

  final CloudBackupOutboxRepository _outbox;
  final ConfigurationService _configuration;
  final Duration flushInterval;

  CloudBackupClient? _clientOverride;
  CloudBackupClient? _httpClient;
  Timer? _timer;
  bool _isMaster = false;
  bool _draining = false;
  CloudBackupStatus _status = const CloudBackupStatus();

  CloudBackupStatus get status => _status;

  bool get isEnabled =>
      _isMaster && _configuration.features.isEnabled('cloudBackup');

  /// Inject a fake client (tests) or clear to use [HttpCloudBackupClient].
  void useClient(CloudBackupClient? client) {
    _clientOverride = client;
    if (client == null) {
      _disposeHttpClient();
    }
  }

  CloudBackupClient? get _client {
    if (_clientOverride != null) return _clientOverride;
    return _httpClient;
  }

  /// Start background drain on the billing master only.
  Future<void> start({required bool isMaster}) async {
    _isMaster = isMaster;
    if (!isMaster) {
      await stop();
      return;
    }
    final meta = await _outbox.ensureMeta();
    if (meta.hasEndpoint && _clientOverride == null) {
      _disposeHttpClient();
      _httpClient = HttpCloudBackupClient(baseUrl: meta.endpointUrl!);
    }
    await _refreshStatus();
    _timer?.cancel();
    _timer = Timer.periodic(flushInterval, (_) {
      unawaited(flushOnce());
    });
    if (isEnabled) {
      await flushOnce();
    }
  }

  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    _disposeHttpClient();
    _status = _status.copyWith(running: false);
    notifyListeners();
  }

  /// Persist backup endpoint (optional). Empty clears HTTP transport.
  Future<void> configureEndpoint(String? endpointUrl) async {
    final meta = await _outbox.ensureMeta(endpointUrl: endpointUrl);
    _disposeHttpClient();
    if (meta.hasEndpoint && _clientOverride == null) {
      _httpClient = HttpCloudBackupClient(baseUrl: meta.endpointUrl!);
    }
    await _refreshStatus();
  }

  /// Enqueue a configuration snapshot for conflict-safe upload.
  Future<void> enqueueConfiguration(ConfigurationSnapshot snapshot) async {
    if (!_isMaster) return;
    if (!_configuration.features.isEnabled('cloudBackup')) return;
    try {
      final meta = await _outbox.ensureMeta();
      final locationId = snapshot.effectiveLocationId;
      final envelope = CloudConfigEnvelope(
        deviceId: meta.deviceId,
        snapshot: snapshot,
        locationId: locationId,
        uploadedAt: DateTime.now(),
      );
      await _outbox.enqueue(
        id: 'config-$locationId-v${snapshot.configurationVersion}',
        kind: CloudBackupKind.configuration,
        payloadJson: jsonEncode(envelope.toJson()),
      );
      await _refreshStatus();
      unawaited(flushOnce());
    } catch (e, st) {
      NetworkDebugLog.error(
        'Cloud backup enqueue configuration failed',
        error: e,
        stackTrace: st,
      );
    }
  }

  /// Enqueue an immutable sale for idempotent upload.
  Future<void> enqueueSale(Sale sale) async {
    if (!_isMaster) return;
    if (!_configuration.features.isEnabled('cloudBackup')) return;
    try {
      await _outbox.enqueue(
        id: 'sale-${sale.saleId}',
        kind: CloudBackupKind.sale,
        payloadJson: jsonEncode(sale.toJson()),
      );
      await _refreshStatus();
      unawaited(flushOnce());
    } catch (e, st) {
      NetworkDebugLog.error(
        'Cloud backup enqueue sale failed',
        error: e,
        stackTrace: st,
      );
    }
  }

  /// Drain pending outbox rows. Never throws to callers.
  Future<CloudBackupStatus> flushOnce() async {
    if (_draining) {
      // Wait for the in-flight drain so callers don't race unawaited flushes.
      while (_draining) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      return _status;
    }
    if (!isEnabled) {
      await _refreshStatus();
      return _status;
    }
    final client = _client;
    if (client == null) {
      await _refreshStatus(
        lastError: 'Cloud backup endpoint not configured',
      );
      return _status;
    }

    _draining = true;
    _status = _status.copyWith(running: true, enabled: true);
    notifyListeners();
    try {
      final pending = await _outbox.fetchPending();
      var lastConfigVersion = _status.lastConfigVersionUploaded;
      for (final row in pending) {
        try {
          if (row.kind == CloudBackupKind.configuration) {
            final uploaded = await _uploadConfiguration(client, row);
            if (uploaded != null) {
              lastConfigVersion = uploaded;
            }
          } else if (row.kind == CloudBackupKind.sale) {
            await _uploadSale(client, row);
          } else {
            await _outbox.markAcked(row.id);
            continue;
          }
          await _outbox.markAcked(row.id);
        } catch (e) {
          await _outbox.markFailed(row.id, e.toString());
          await _outbox.recordFailure(e.toString());
          NetworkDebugLog.error(
            'Cloud backup upload failed for ${row.id}',
            error: e,
          );
        }
      }
      await _outbox.recordSuccess(configVersionUploaded: lastConfigVersion);
      await _refreshStatus(clearLastError: true);
    } catch (e, st) {
      NetworkDebugLog.error(
        'Cloud backup flush failed',
        error: e,
        stackTrace: st,
      );
      await _refreshStatus(lastError: e.toString());
    } finally {
      _draining = false;
      _status = _status.copyWith(running: false, enabled: isEnabled);
      notifyListeners();
    }
    return _status;
  }

  /// Pull cloud config when newer than local (disaster recovery).
  ///
  /// Rejects envelopes whose [CloudConfigEnvelope.effectiveLocationId] does not
  /// match this edge's active location (prevents cross-site overwrite).
  Future<bool> restoreConfigurationIfNewer() async {
    if (!_isMaster || !isEnabled) return false;
    final client = _client;
    if (client == null) return false;
    final remote = await client.fetchConfiguration();
    if (remote == null) return false;
    final localLocation = _configuration.activeLocationId;
    final remoteLocation = remote.effectiveLocationId;
    if (remoteLocation != localLocation) {
      NetworkDebugLog.sync(
        'Cloud restore skipped — location mismatch '
        '(remote=$remoteLocation local=$localLocation)',
      );
      return false;
    }
    if (remote.configurationVersion <=
        _configuration.configurationVersion) {
      return false;
    }
    await _configuration.replaceSnapshot(
      remote.snapshot,
      bumpVersion: false,
    );
    return true;
  }

  Future<int?> _uploadConfiguration(
    CloudBackupClient client,
    CloudBackupOutboxRow row,
  ) async {
    final json = jsonDecode(row.payloadJson) as Map<String, dynamic>;
    final envelope = CloudConfigEnvelope.fromJson(json);
    final head = await client.fetchConfigurationHead();
    if (head != null &&
        head.configurationVersion >= envelope.configurationVersion) {
      // Conflict-safe skip — remote already has equal/newer version.
      return head.configurationVersion;
    }
    await client.putConfiguration(envelope);
    return envelope.configurationVersion;
  }

  Future<void> _uploadSale(
    CloudBackupClient client,
    CloudBackupOutboxRow row,
  ) async {
    final json = jsonDecode(row.payloadJson) as Map<String, dynamic>;
    await client.putSale(json);
  }

  Future<void> _refreshStatus({
    String? lastError,
    bool clearLastError = false,
  }) async {
    final meta = await _outbox.readMeta();
    final pending = await _outbox.countPending();
    _status = CloudBackupStatus(
      enabled: isEnabled,
      running: _draining,
      pendingCount: pending,
      lastSuccessAt: meta.lastSuccessAt,
      lastError: clearLastError
          ? null
          : (lastError ?? meta.lastError ?? _status.lastError),
      lastConfigVersionUploaded: meta.lastConfigVersionUploaded,
      deviceId: meta.deviceId,
      endpointConfigured: meta.hasEndpoint || _clientOverride != null,
    );
    notifyListeners();
  }

  void _disposeHttpClient() {
    final client = _httpClient;
    _httpClient = null;
    if (client is HttpCloudBackupClient) {
      client.close();
    }
  }

  @visibleForTesting
  Future<void> resetForTesting() async {
    await stop();
    _isMaster = false;
    _clientOverride = null;
    _status = const CloudBackupStatus();
  }
}
