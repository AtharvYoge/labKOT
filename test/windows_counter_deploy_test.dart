import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/services/network/lan_ipv4.dart';
import 'package:restaurant_pos/services/network/port_bind_error.dart';
import 'package:restaurant_pos/services/windows/windows_counter_paths.dart';

void main() {
  tearDown(() {
    WindowsCounterPaths.overrideRootForTesting(null);
  });

  group('LanIpv4', () {
    test('drops loopback, wildcard, and link-local', () {
      final selected = LanIpv4.select([
        '127.0.0.1',
        '0.0.0.0',
        'localhost',
        '169.254.10.2',
        '192.168.1.40',
      ]);
      expect(selected.addresses, ['192.168.1.40']);
      expect(selected.primary, '192.168.1.40');
    });

    test('prefers RFC1918 over public addresses', () {
      final selected = LanIpv4.select(['8.8.8.8', '10.0.0.5', '172.16.4.2']);
      expect(selected.primary, isNot('8.8.8.8'));
      expect(LanIpv4.isRfc1918(selected.primary!), isTrue);
    });

    test('handles Ethernet and Wi-Fi private ranges', () {
      final selected = LanIpv4.select(['192.168.0.12', '10.8.0.4']);
      expect(selected.addresses, containsAll(['192.168.0.12', '10.8.0.4']));
      expect(selected.primary, isNotNull);
    });
  });

  group('WindowsCounterPaths', () {
    test('migrates a legacy FFI database once and never overwrites', () async {
      final tmp = await Directory.systemTemp.createTemp('labkot_win_db_');
      addTearDown(() async {
        if (await tmp.exists()) await tmp.delete(recursive: true);
      });
      final destRoot = Directory('${tmp.path}/counter');
      final legacy = File('${tmp.path}/legacy.db');
      await legacy.writeAsString('legacy-bytes');

      final first = await WindowsCounterPaths.prepareDatabaseFile(
        root: destRoot,
        legacyOverride: legacy,
      );
      expect(await first.exists(), isTrue);
      expect(await first.readAsString(), 'legacy-bytes');

      await first.writeAsString('production-bytes');
      await legacy.writeAsString('newer-legacy');
      final second = await WindowsCounterPaths.prepareDatabaseFile(
        root: destRoot,
        legacyOverride: legacy,
      );
      expect(await second.readAsString(), 'production-bytes');
    });

    test('writes a daily backup without deleting the source', () async {
      final tmp = await Directory.systemTemp.createTemp('labkot_win_bak_');
      addTearDown(() async {
        if (await tmp.exists()) await tmp.delete(recursive: true);
      });
      final source = File('${tmp.path}/restaurant_pos.db');
      await source.writeAsString('live-db');
      await WindowsCounterPaths.writeDailyBackup(source, root: tmp);
      expect(await source.readAsString(), 'live-db');
      final backups = WindowsCounterPaths.backupsDir(tmp)
          .listSync()
          .whereType<File>()
          .toList();
      expect(backups, isNotEmpty);
      expect(await backups.first.readAsString(), 'live-db');
    });
  });

  test('port-in-use errors tell staff not to change 8765', () {
    final text = friendlyPortBindError(
      const SocketException('Address already in use (errno = 48)'),
      8765,
    );
    expect(text, contains('8765'));
    expect(text.toLowerCase(), contains('already in use'));
    expect(text, contains('cannot be changed'));
  });
}
