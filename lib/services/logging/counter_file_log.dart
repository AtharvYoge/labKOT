import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../windows/windows_counter_paths.dart';

/// Production file log for Windows Counter. No-op until [initialize].
///
/// Never writes PINs, JWTs, Bearer tokens, or license salts.
class CounterFileLog {
  CounterFileLog._();

  static IOSink? _sink;
  static bool _initialized = false;

  static Future<void> initialize({Directory? root}) async {
    if (_initialized) return;
    if (kIsWeb) return;
    if (!Platform.isWindows && root == null) return;
    try {
      final dir = WindowsCounterPaths.logsDir(root);
      await dir.create(recursive: true);
      await _trimOldLogs(dir);
      final stamp = DateTime.now();
      final name =
          'counter-${stamp.year.toString().padLeft(4, '0')}'
          '${stamp.month.toString().padLeft(2, '0')}'
          '${stamp.day.toString().padLeft(2, '0')}.log';
      final file = File(p.join(dir.path, name));
      _sink = file.openWrite(mode: FileMode.append);
      _initialized = true;
      info('Counter log started');
    } catch (_) {
      _sink = null;
      _initialized = false;
    }
  }

  static void info(String message) => _write('INFO', message);

  static void warn(String message) => _write('WARN', message);

  static void error(String message, {Object? error}) {
    _write('ERROR', message);
    if (error != null) {
      _write('ERROR', 'cause: ${_sanitize(error.toString())}');
    }
  }

  static Future<void> dispose() async {
    info('Counter log stopping');
    await _sink?.flush();
    await _sink?.close();
    _sink = null;
    _initialized = false;
  }

  static void _write(String level, String message) {
    if (!_initialized) return;
    final line =
        '${DateTime.now().toIso8601String()} [$level] ${_sanitize(message)}\n';
    try {
      _sink?.write(line);
    } catch (_) {}
  }

  static String _sanitize(String raw) {
    var out = raw;
    if (RegExp(
      r'\b(password|passwd|jwt|bearer|authorization|revenuecat|license_salt|labkot_license)\b',
      caseSensitive: false,
    ).hasMatch(out)) {
      return '[redacted log line]';
    }
    if (RegExp(r'\bpin\s*[:=]', caseSensitive: false).hasMatch(out)) {
      return '[redacted log line]';
    }
    out = out.replaceAll(
      RegExp(r'Bearer\s+\S+', caseSensitive: false),
      'Bearer [redacted]',
    );
    return out;
  }

  static Future<void> _trimOldLogs(Directory dir) async {
    final files =
        dir
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.log'))
            .toList()
          ..sort((a, b) => b.path.compareTo(a.path));
    for (final extra in files.skip(7)) {
      try {
        await extra.delete();
      } catch (_) {}
    }
  }
}
