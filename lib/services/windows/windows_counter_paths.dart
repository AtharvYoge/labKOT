import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

/// Writable Counter data outside Program Files.
///
/// Production (Windows): `%LOCALAPPDATA%\LabKOT\Counter\`
/// Android / other OS: not used — [DatabaseService] keeps sqflite defaults.
class WindowsCounterPaths {
  WindowsCounterPaths._();

  static const dbFileName = 'restaurant_pos.db';
  static const maxDailyBackups = 7;

  static Directory? _overrideRoot;

  @visibleForTesting
  static void overrideRootForTesting(Directory? directory) {
    _overrideRoot = directory;
  }

  static Directory dataRoot() {
    final override = _overrideRoot;
    if (override != null) return override;
    final local = Platform.environment['LOCALAPPDATA']?.trim();
    if (local == null || local.isEmpty) {
      throw StateError('LOCALAPPDATA is not set');
    }
    return Directory(p.join(local, 'LabKOT', 'Counter'));
  }

  static File databaseFile([Directory? root]) =>
      File(p.join((root ?? dataRoot()).path, dbFileName));

  static Directory backupsDir([Directory? root]) =>
      Directory(p.join((root ?? dataRoot()).path, 'backups'));

  static Directory logsDir([Directory? root]) =>
      Directory(p.join((root ?? dataRoot()).path, 'logs'));

  /// Previous FFI default (CWD-relative) used by unpackaged `flutter run`.
  static File legacyFfiDatabase() => File(
        p.join(
          Directory.current.path,
          '.dart_tool',
          'sqflite_common_ffi',
          'databases',
          dbFileName,
        ),
      );

  /// Creates the data directory, migrates a legacy FFI DB once, never overwrites.
  static Future<File> prepareDatabaseFile({
    Directory? root,
    File? legacyOverride,
  }) async {
    final dir = root ?? dataRoot();
    await dir.create(recursive: true);
    final dest = databaseFile(dir);
    if (!await dest.exists()) {
      final legacy = legacyOverride ?? legacyFfiDatabase();
      if (await legacy.exists()) {
        await legacy.copy(dest.path);
      }
    }
    return dest;
  }

  /// Best-effort daily copy. Never deletes or overwrites [source].
  static Future<void> writeDailyBackup(File source, {Directory? root}) async {
    if (!await source.exists()) return;
    final backups = backupsDir(root);
    await backups.create(recursive: true);
    final stamp = DateTime.now();
    final name =
        'restaurant_pos-${stamp.year.toString().padLeft(4, '0')}'
        '${stamp.month.toString().padLeft(2, '0')}'
        '${stamp.day.toString().padLeft(2, '0')}.db';
    final dest = File(p.join(backups.path, name));
    await source.copy(dest.path);
    await _trimBackups(backups);
  }

  static Future<void> _trimBackups(Directory backups) async {
    final files = backups
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.db'))
        .toList()
      ..sort((a, b) => b.path.compareTo(a.path));
    if (files.length <= maxDailyBackups) return;
    for (final extra in files.skip(maxDailyBackups)) {
      try {
        await extra.delete();
      } catch (_) {}
    }
  }
}
