import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../models/owner/owner_analytics_snapshot.dart';
import '../network/server_config.dart';

/// LAN client for remote owner analytics (read-only GET).
class OwnerAnalyticsClient {
  OwnerAnalyticsClient({http.Client? httpClient})
      : _http = httpClient ?? http.Client(),
        _owned = httpClient == null;

  final http.Client _http;
  final bool _owned;

  Uri get _uri => Uri.parse(
        'http://${ServerConfig.host}:${ServerConfig.port}/api/owner/analytics',
      );

  Future<OwnerAnalyticsSnapshot?> fetchAnalytics({
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final response = await _http.get(_uri).timeout(timeout);
    if (response.statusCode != 200) return null;
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    return OwnerAnalyticsSnapshot.fromJson(body);
  }

  void close() {
    if (_owned) _http.close();
  }
}
