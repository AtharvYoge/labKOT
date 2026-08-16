import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'cloud_backup_models.dart';

/// Transport for optional cloud backup (never the operational source of truth).
abstract class CloudBackupClient {
  Future<CloudConfigHead?> fetchConfigurationHead();

  Future<CloudConfigEnvelope?> fetchConfiguration();

  /// Conflict-safe PUT: implementations must reject when remote version >= local.
  Future<void> putConfiguration(CloudConfigEnvelope envelope);

  /// Idempotent upsert by sale_id.
  Future<void> putSale(Map<String, dynamic> saleJson);
}

/// In-memory client for tests / offline Studio demos.
class MemoryCloudBackupClient implements CloudBackupClient {
  CloudConfigEnvelope? configuration;
  final Map<String, Map<String, dynamic>> sales = {};
  int putConfigurationCount = 0;
  int putSaleCount = 0;
  bool failNextPut = false;
  String? failMessage;

  void failNext({String message = 'simulated cloud failure'}) {
    failNextPut = true;
    failMessage = message;
  }

  void _maybeFail() {
    if (!failNextPut) return;
    failNextPut = false;
    throw StateError(failMessage ?? 'simulated cloud failure');
  }

  @override
  Future<CloudConfigHead?> fetchConfigurationHead() async {
    final current = configuration;
    if (current == null) return null;
    return CloudConfigHead(
      configurationVersion: current.configurationVersion,
      updatedAt: current.uploadedAt,
      deviceId: current.deviceId,
      locationId: current.effectiveLocationId,
    );
  }

  @override
  Future<CloudConfigEnvelope?> fetchConfiguration() async => configuration;

  @override
  Future<void> putConfiguration(CloudConfigEnvelope envelope) async {
    _maybeFail();
    final remote = configuration;
    if (remote != null &&
        remote.configurationVersion >= envelope.configurationVersion) {
      // Conflict-safe: equal or newer remote wins — no overwrite.
      return;
    }
    configuration = envelope;
    putConfigurationCount += 1;
  }

  @override
  Future<void> putSale(Map<String, dynamic> saleJson) async {
    _maybeFail();
    final saleId =
        saleJson['sale_id']?.toString() ?? saleJson['saleId']?.toString();
    if (saleId == null || saleId.isEmpty) {
      throw StateError('sale payload missing sale_id');
    }
    final isNew = !sales.containsKey(saleId);
    sales[saleId] = Map<String, dynamic>.from(saleJson);
    if (isNew) putSaleCount += 1;
  }

  @visibleForTesting
  void reset() {
    configuration = null;
    sales.clear();
    putConfigurationCount = 0;
    putSaleCount = 0;
    failNextPut = false;
    failMessage = null;
  }
}

/// HTTP client for a simple backup endpoint (JSON REST).
///
/// Expected routes (server-owned):
/// - GET  `{base}/configuration/head` → `{configurationVersion, updatedAt?, deviceId?}`
/// - GET  `{base}/configuration` → [CloudConfigEnvelope]
/// - PUT  `{base}/configuration` body [CloudConfigEnvelope]
/// - PUT  `{base}/sales/{saleId}` body sale JSON
class HttpCloudBackupClient implements CloudBackupClient {
  HttpCloudBackupClient({
    required this.baseUrl,
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 12),
  }) : _http = httpClient ?? http.Client();

  final String baseUrl;
  final http.Client _http;
  final Duration timeout;

  Uri _uri(String path) {
    final root = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    return Uri.parse('$root$path');
  }

  @override
  Future<CloudConfigHead?> fetchConfigurationHead() async {
    final response = await _http
        .get(_uri('/configuration/head'))
        .timeout(timeout);
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw StateError('cloud head failed: HTTP ${response.statusCode}');
    }
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    return CloudConfigHead(
      configurationVersion:
          (body['configurationVersion'] as num?)?.toInt() ?? 0,
      updatedAt: body['updatedAt'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              (body['updatedAt'] as num).toInt(),
            ),
      deviceId: body['deviceId']?.toString(),
      locationId: body['locationId']?.toString(),
    );
  }

  @override
  Future<CloudConfigEnvelope?> fetchConfiguration() async {
    final response = await _http.get(_uri('/configuration')).timeout(timeout);
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw StateError('cloud config get failed: HTTP ${response.statusCode}');
    }
    return CloudConfigEnvelope.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  @override
  Future<void> putConfiguration(CloudConfigEnvelope envelope) async {
    final head = await fetchConfigurationHead();
    if (head != null &&
        head.configurationVersion >= envelope.configurationVersion) {
      return;
    }
    final response = await _http
        .put(
          _uri('/configuration'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(envelope.toJson()),
        )
        .timeout(timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError('cloud config put failed: HTTP ${response.statusCode}');
    }
  }

  @override
  Future<void> putSale(Map<String, dynamic> saleJson) async {
    final saleId =
        saleJson['sale_id']?.toString() ?? saleJson['saleId']?.toString() ?? '';
    if (saleId.isEmpty) {
      throw StateError('sale payload missing sale_id');
    }
    final response = await _http
        .put(
          _uri('/sales/$saleId'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(saleJson),
        )
        .timeout(timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError('cloud sale put failed: HTTP ${response.statusCode}');
    }
  }

  void close() => _http.close();
}
