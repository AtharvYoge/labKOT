import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../models/insights/insight.dart';
import '../network/server_config.dart';

/// LAN client for remote AI insights (read-only GET).
class AiInsightsClient {
  AiInsightsClient({http.Client? httpClient})
      : _http = httpClient ?? http.Client(),
        _owned = httpClient == null;

  final http.Client _http;
  final bool _owned;

  Uri get _uri => Uri.parse(
        'http://${ServerConfig.host}:${ServerConfig.port}/api/owner/insights',
      );

  Future<AiInsightsSnapshot?> fetchInsights({
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final response = await _http.get(_uri).timeout(timeout);
    if (response.statusCode != 200) return null;
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    return AiInsightsSnapshot.fromJson(body);
  }

  void close() {
    if (_owned) _http.close();
  }
}
