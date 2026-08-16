import 'package:http/http.dart' as http;

/// Local probe of the existing Counter HTTP server (no new backend).
class CounterHttpProbe {
  CounterHttpProbe._();

  static Future<String> test({required int port, String? lanIp}) async {
    final targets = <String>['127.0.0.1'];
    final lan = lanIp?.trim();
    if (lan != null && lan.isNotEmpty && lan != '127.0.0.1') {
      targets.add(lan);
    }
    final failures = <String>[];
    for (final host in targets) {
      try {
        final uri = Uri.http('$host:$port', '/api/configuration/version');
        final response = await http
            .get(uri)
            .timeout(const Duration(seconds: 4));
        if (response.statusCode == 200) {
          return 'Counter responded at $host:$port';
        }
        failures.add('$host:$port HTTP ${response.statusCode}');
      } catch (_) {
        failures.add('$host:$port unreachable');
      }
    }
    return 'Could not reach Counter on port $port. ${failures.join('; ')}';
  }
}
