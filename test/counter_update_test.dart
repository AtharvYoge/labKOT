import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/services/updates/update_manifest.dart';

String manifestJson({
  Object? product = 'labkot-counter',
  Object? version = '1.0.1',
  Object? installer = 'LabKOT-Counter-Setup-1.0.1.exe',
  Object? sha256 =
      'AB12cd34ef56ab12cd34ef56ab12cd34ef56ab12cd34ef56ab12cd34ef56ab12',
  Object? sizeBytes = 52428800,
  Object? url,
}) {
  return jsonEncode({
    'product': product,
    'version': version,
    'installer': installer,
    'sha256': sha256,
    'sizeBytes': sizeBytes,
    'url': ?url,
    'publishedAt': '2026-08-16T00:00:00Z',
  });
}

void main() {
  const feed =
      'https://github.com/AtharvYoge/labKOT/releases/latest/download/latest.json';

  test('parses a published manifest and normalizes the hash', () {
    final manifest = UpdateManifest.tryParse(manifestJson());
    expect(manifest, isNotNull);
    expect(manifest!.version, '1.0.1');
    expect(manifest.installer, 'LabKOT-Counter-Setup-1.0.1.exe');
    expect(manifest.sha256, manifest.sha256.toLowerCase());
    expect(manifest.sizeBytes, 52428800);
  });

  test('rejects manifests the updater cannot trust', () {
    expect(UpdateManifest.tryParse('not json'), isNull);
    expect(UpdateManifest.tryParse('[1,2,3]'), isNull);
    expect(UpdateManifest.tryParse(manifestJson(product: 'other')), isNull);
    expect(UpdateManifest.tryParse(manifestJson(version: '1.0')), isNull);
    expect(
      UpdateManifest.tryParse(manifestJson(version: '1.0.0-beta')),
      isNull,
    );
    expect(
      UpdateManifest.tryParse(manifestJson(installer: '..\\evil.exe')),
      isNull,
    );
    expect(
      UpdateManifest.tryParse(manifestJson(installer: 'dir/evil.exe')),
      isNull,
    );
    expect(
      UpdateManifest.tryParse(manifestJson(installer: 'C:evil.exe')),
      isNull,
    );
    expect(
      UpdateManifest.tryParse(manifestJson(installer: 'notes.txt')),
      isNull,
    );
    expect(UpdateManifest.tryParse(manifestJson(sha256: 'abc123')), isNull);
    expect(UpdateManifest.tryParse(manifestJson(sizeBytes: 0)), isNull);
    expect(UpdateManifest.tryParse(manifestJson(sizeBytes: 'big')), isNull);
  });

  test('only strictly newer versions are offered', () {
    final manifest = UpdateManifest.tryParse(manifestJson(version: '1.0.1'))!;
    expect(manifest.isNewerThan('1.0.0'), isTrue);
    expect(manifest.isNewerThan('1.0.1'), isFalse);
    expect(manifest.isNewerThan('1.0.2'), isFalse);
    expect(manifest.isNewerThan('not-a-version'), isFalse);

    expect(UpdateManifest.compareVersions('1.10.0', '1.9.9'), greaterThan(0));
    expect(UpdateManifest.compareVersions('2.0.0', '1.99.99'), greaterThan(0));
    expect(UpdateManifest.compareVersions('1.0.0', '1.0.0'), 0);
    expect(UpdateManifest.compareVersions('garbage', '1.0.0'), 0);
  });

  test('resolves the installer next to the feed manifest', () {
    final manifest = UpdateManifest.tryParse(manifestJson())!;
    final uri = manifest.installerUri(feedUrl: feed);
    expect(
      uri.toString(),
      'https://github.com/AtharvYoge/labKOT/releases/latest/download/LabKOT-Counter-Setup-1.0.1.exe',
    );
  });

  test('honors an absolute https url and refuses plain http by default', () {
    final absolute = UpdateManifest.tryParse(
      manifestJson(url: 'https://updates.labkot.app/counter/setup.exe'),
    )!;
    expect(
      absolute.installerUri(feedUrl: feed).toString(),
      'https://updates.labkot.app/counter/setup.exe',
    );

    final insecure = UpdateManifest.tryParse(
      manifestJson(url: 'http://updates.labkot.app/counter/setup.exe'),
    )!;
    expect(
      () => insecure.installerUri(feedUrl: feed),
      throwsA(isA<StateError>()),
    );
    expect(
      insecure.installerUri(feedUrl: feed, allowInsecure: true).toString(),
      'http://updates.labkot.app/counter/setup.exe',
    );

    final manifest = UpdateManifest.tryParse(manifestJson())!;
    expect(
      () => manifest.installerUri(feedUrl: 'http://example.com/latest.json'),
      throwsA(isA<StateError>()),
    );
  });
}
