import 'dart:convert';

/// Published `latest.json` describing the newest LabKOT Counter installer.
///
/// Produced by `tool/build_windows_counter.ps1` and uploaded next to the
/// versioned installer by the Windows Counter release workflow. Parsing is
/// strict: anything malformed is rejected so the updater never runs an
/// unexpected binary.
class UpdateManifest {
  const UpdateManifest({
    required this.version,
    required this.installer,
    required this.sha256,
    required this.sizeBytes,
    this.absoluteUrl,
    this.publishedAt,
  });

  static const product = 'labkot-counter';

  /// Semver `major.minor.patch` of the published installer.
  final String version;

  /// Installer asset filename (no path components allowed).
  final String installer;

  /// Lowercase hex SHA-256 of the installer, verified before launch.
  final String sha256;

  /// Exact installer size; downloads that differ are discarded.
  final int sizeBytes;

  /// Optional absolute download URL; otherwise resolved next to the feed.
  final String? absoluteUrl;

  final String? publishedAt;

  static final _versionPattern = RegExp(r'^\d+\.\d+\.\d+$');
  static final _sha256Pattern = RegExp(r'^[0-9a-fA-F]{64}$');

  /// Returns null unless every field is present and safe.
  static UpdateManifest? tryParse(String jsonText) {
    Object? decoded;
    try {
      decoded = jsonDecode(jsonText);
    } catch (_) {
      return null;
    }
    if (decoded is! Map) return null;

    if (decoded['product'] != product) return null;

    final version = decoded['version'];
    if (version is! String || !_versionPattern.hasMatch(version)) return null;

    final installer = decoded['installer'];
    if (installer is! String ||
        !installer.toLowerCase().endsWith('.exe') ||
        installer.contains('/') ||
        installer.contains('\\') ||
        installer.contains('..') ||
        installer.contains(':')) {
      return null;
    }

    final sha256 = decoded['sha256'];
    if (sha256 is! String || !_sha256Pattern.hasMatch(sha256)) return null;

    final sizeBytes = decoded['sizeBytes'];
    if (sizeBytes is! int || sizeBytes <= 0) return null;

    final url = decoded['url'];

    return UpdateManifest(
      version: version,
      installer: installer,
      sha256: sha256.toLowerCase(),
      sizeBytes: sizeBytes,
      absoluteUrl: url is String && url.isNotEmpty ? url : null,
      publishedAt: decoded['publishedAt']?.toString(),
    );
  }

  bool isNewerThan(String installedVersion) =>
      compareVersions(version, installedVersion) > 0;

  /// Download location for [installer].
  ///
  /// Uses [absoluteUrl] when published, otherwise the installer is expected
  /// next to the manifest (GitHub `releases/latest/download/...` layout).
  /// Only https is accepted unless [allowInsecure] (debug/LAN testing).
  Uri installerUri({required String feedUrl, bool allowInsecure = false}) {
    Uri validated(String raw) {
      final uri = Uri.parse(raw);
      final secure = uri.scheme == 'https';
      final insecureOk = allowInsecure && uri.scheme == 'http';
      if (!secure && !insecureOk) {
        throw StateError('Update URL must use https: $raw');
      }
      return uri;
    }

    final absolute = absoluteUrl;
    if (absolute != null) return validated(absolute);

    final feed = validated(feedUrl);
    final segments = List<String>.from(feed.pathSegments);
    if (segments.isNotEmpty) segments.removeLast();
    segments.add(installer);
    return feed.replace(pathSegments: segments);
  }

  /// Numeric semver compare; malformed input compares as equal so the
  /// updater never offers an update it cannot reason about.
  static int compareVersions(String a, String b) {
    final partsA = _parts(a);
    final partsB = _parts(b);
    if (partsA == null || partsB == null) return 0;
    for (var i = 0; i < 3; i++) {
      final delta = partsA[i].compareTo(partsB[i]);
      if (delta != 0) return delta;
    }
    return 0;
  }

  static List<int>? _parts(String version) {
    final bits = version.trim().split('.');
    if (bits.length != 3) return null;
    final parsed = <int>[];
    for (final bit in bits) {
      final value = int.tryParse(bit);
      if (value == null || value < 0) return null;
      parsed.add(value);
    }
    return parsed;
  }
}
