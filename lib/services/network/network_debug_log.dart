import 'package:flutter/foundation.dart';

/// Tagged debug output for LAN server/client troubleshooting.
class NetworkDebugLog {
  static const _server = '[POS-SERVER]';
  static const _client = '[POS-CLIENT]';
  static const _sync = '[POS-SYNC]';
  static const _ws = '[POS-WS]';
  static const _ui = '[POS-UI]';
  static const _error = '[POS-ERROR]';

  static void server(String message) => _print(_server, message);

  static void client(String message) => _print(_client, message);

  static void sync(String message) => _print(_sync, message);

  static void ws(String message) => _print(_ws, message);

  static void ui(String message) => _print(_ui, message);

  static void error(String message, {Object? error, StackTrace? stackTrace}) {
    debugPrint('$_error $message');
    if (error != null) {
      debugPrint('$_error   cause: $error');
    }
    if (stackTrace != null && kDebugMode) {
      debugPrint('$_error   stack: $stackTrace');
    }
  }

  static void _print(String tag, String message) {
    if (!kDebugMode) return;
    debugPrint('$tag $message');
  }
}
