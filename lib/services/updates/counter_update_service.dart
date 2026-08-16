import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../../release/app_release_info.dart';
import '../logging/counter_file_log.dart';
import 'update_manifest.dart';

enum CounterUpdatePhase {
  idle,
  checking,
  upToDate,
  updateAvailable,
  downloading,
  restarting,
  failed,
}

/// Windows Counter self-update: poll a published manifest, download the
/// official installer, verify its SHA-256, then relaunch through Inno Setup.
///
/// Safety rails:
/// - Never installs without an explicit staff action.
/// - Installer is downloaded to the system temp folder and verified against
///   the manifest hash + size before it is ever executed.
/// - The installer replaces application binaries only —
///   `%LOCALAPPDATA%\LabKOT\Counter` (SQLite, backups, logs, configuration)
///   is never touched by an update.
/// - Background check failures stay silent (restaurants are offline-first).
class CounterUpdateService extends ChangeNotifier {
  CounterUpdateService._();
  static final CounterUpdateService instance = CounterUpdateService._();

  /// Manifest URL; override per deployment with
  /// `--dart-define=LABKOT_UPDATE_FEED_URL=...`. Empty disables updates.
  static const feedUrl = String.fromEnvironment(
    'LABKOT_UPDATE_FEED_URL',
    defaultValue:
        'https://github.com/AtharvYoge/labKOT/releases/latest/download/latest.json',
  );

  static const _requestTimeout = Duration(seconds: 20);
  static const _downloadStallTimeout = Duration(seconds: 60);
  static const _autoCheckDelay = Duration(seconds: 20);
  static const _autoCheckInterval = Duration(hours: 12);

  CounterUpdatePhase phase = CounterUpdatePhase.idle;
  UpdateManifest? manifest;

  /// 0..1 while [CounterUpdatePhase.downloading].
  double downloadProgress = 0;
  String? errorText;

  Timer? _initialTimer;
  Timer? _periodicTimer;
  bool _busy = false;

  bool get isSupported =>
      !kIsWeb && Platform.isWindows && feedUrl.trim().isNotEmpty;

  /// True once a newer verified-parseable release is known.
  bool get updateAvailable =>
      manifest != null &&
      (phase == CounterUpdatePhase.updateAvailable ||
          phase == CounterUpdatePhase.downloading ||
          phase == CounterUpdatePhase.restarting);

  /// Start quiet background checks (release Windows builds only).
  void startAutoCheck() {
    if (!isSupported || kDebugMode || _periodicTimer != null) return;
    _initialTimer = Timer(_autoCheckDelay, () => unawaited(checkForUpdates()));
    _periodicTimer = Timer.periodic(
      _autoCheckInterval,
      (_) => unawaited(checkForUpdates()),
    );
  }

  Future<void> checkForUpdates({bool manual = false}) async {
    if (!isSupported || _busy) return;
    _busy = true;
    phase = CounterUpdatePhase.checking;
    errorText = null;
    notifyListeners();
    try {
      final response = await http
          .get(Uri.parse(feedUrl))
          .timeout(_requestTimeout);
      if (response.statusCode != 200) {
        throw StateError('update feed HTTP ${response.statusCode}');
      }
      final parsed = UpdateManifest.tryParse(response.body);
      if (parsed == null) {
        throw StateError('update feed is not a valid LabKOT Counter manifest');
      }
      if (parsed.isNewerThan(AppReleaseInfo.versionName)) {
        manifest = parsed;
        phase = CounterUpdatePhase.updateAvailable;
        CounterFileLog.info(
          'Update available: ${parsed.version} '
          '(installed ${AppReleaseInfo.versionName})',
        );
      } else {
        manifest = null;
        phase = CounterUpdatePhase.upToDate;
      }
    } catch (e) {
      manifest = null;
      phase = manual ? CounterUpdatePhase.failed : CounterUpdatePhase.idle;
      errorText = manual
          ? 'Could not check for updates. Counter works offline as usual — '
                'try again when this computer has internet.'
          : null;
      CounterFileLog.warn('Update check failed: $e');
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Download + verify the published installer, then hand off and exit.
  ///
  /// On success this method does not return: the verified installer is
  /// started detached with `/SILENT /AUTORELAUNCH=1` and Counter exits so
  /// binaries can be replaced. Inno Setup reopens Counter when finished.
  Future<void> downloadAndInstall() async {
    final target = manifest;
    if (!isSupported || target == null || _busy) return;
    _busy = true;
    phase = CounterUpdatePhase.downloading;
    downloadProgress = 0;
    errorText = null;
    notifyListeners();

    http.Client? client;
    IOSink? sink;
    try {
      final uri = target.installerUri(
        feedUrl: feedUrl,
        allowInsecure: kDebugMode,
      );
      final directory = Directory(
        p.join(Directory.systemTemp.path, 'LabKOTUpdates'),
      );
      await directory.create(recursive: true);
      final installerFile = File(p.join(directory.path, target.installer));
      final partial = File('${installerFile.path}.partial');
      if (await partial.exists()) await partial.delete();

      client = http.Client();
      final response = await client
          .send(http.Request('GET', uri))
          .timeout(_requestTimeout);
      if (response.statusCode != 200) {
        throw StateError('installer download HTTP ${response.statusCode}');
      }

      sink = partial.openWrite();
      final digestSink = _DigestSink();
      final hasher = sha256.startChunkedConversion(digestSink);
      var received = 0;
      var lastNotifiedPercent = -1;
      await for (final chunk in response.stream.timeout(
        _downloadStallTimeout,
      )) {
        sink.add(chunk);
        hasher.add(chunk);
        received += chunk.length;
        final percent = (received * 100 ~/ target.sizeBytes).clamp(0, 100);
        if (percent != lastNotifiedPercent) {
          lastNotifiedPercent = percent;
          downloadProgress = (received / target.sizeBytes).clamp(0.0, 1.0);
          notifyListeners();
        }
      }
      await sink.flush();
      await sink.close();
      sink = null;
      hasher.close();

      if (received != target.sizeBytes) {
        throw StateError(
          'download incomplete ($received of ${target.sizeBytes} bytes)',
        );
      }
      final digest = digestSink.value?.toString() ?? '';
      if (digest != target.sha256) {
        throw StateError('installer checksum mismatch');
      }

      if (await installerFile.exists()) await installerFile.delete();
      await partial.rename(installerFile.path);

      CounterFileLog.info(
        'Update ${target.version} verified (sha256 ok) - restarting to install',
      );
      phase = CounterUpdatePhase.restarting;
      downloadProgress = 1;
      notifyListeners();

      await Process.start(installerFile.path, const [
        '/SILENT',
        '/NORESTART',
        '/FORCECLOSEAPPLICATIONS',
        '/AUTORELAUNCH=1',
      ], mode: ProcessStartMode.detached);

      // Let the "Restarting…" frame paint, flush logs, then exit so the
      // installer can swap binaries. It relaunches Counter automatically.
      await Future<void>.delayed(const Duration(milliseconds: 600));
      await CounterFileLog.dispose();
      exit(0);
    } catch (e) {
      phase = CounterUpdatePhase.failed;
      errorText =
          'Update could not be installed. Nothing was changed — Counter keeps '
          'working and you can try again later.';
      CounterFileLog.error('Update download/install failed', error: e);
      notifyListeners();
    } finally {
      if (sink != null) {
        try {
          await sink.close();
        } catch (_) {}
      }
      client?.close();
      _busy = false;
    }
  }

  @visibleForTesting
  void resetForTesting() {
    _initialTimer?.cancel();
    _periodicTimer?.cancel();
    _initialTimer = null;
    _periodicTimer = null;
    _busy = false;
    phase = CounterUpdatePhase.idle;
    manifest = null;
    downloadProgress = 0;
    errorText = null;
  }
}

class _DigestSink implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
