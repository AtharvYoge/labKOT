import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/models/configuration/configuration_snapshot.dart';
import 'package:restaurant_pos/services/configuration/configuration_service.dart';

import 'support/test_database.dart';

/// Studio edit → version bump → applyRemoteIfNewer → live client re-render.
///
/// Client surfaces (Tables/Menu/Kitchen) read entity labels + branding off the
/// [ConfigurationService] singleton inside a [ListenableBuilder]. These tests
/// drive the service exactly the way a LAN `configuration_updated` push does
/// and assert the cache updates + notifies listeners (the repaint trigger).
/// The widget harness + sqflite FFI combination hangs under `flutter test`,
/// so these are service-level tests using the proven FFI pattern from
/// configuration_engine_test.dart.
void main() {
  setUpAll(configureTestDatabase);

  setUp(() async {
    await resetTestDatabase();
    await ConfigurationService.instance.initialize(isOwner: false);
  });

  test('newer snapshot updates labels and notifies listeners', () async {
    var notifications = 0;
    void listener() => notifications++;
    ConfigurationService.instance.addListener(listener);
    addTearDown(() => ConfigurationService.instance.removeListener(listener));

    expect(ConfigurationService.instance.entities.label('table'), 'Table');

    final before = notifications;
    final applied = await ConfigurationService.instance.applyRemoteIfNewer(
      ConfigurationSnapshot.defaults(version: 50).copyWith(
        entities: EntityConfiguration.defaults().withLabel('table', 'Cabana'),
      ),
    );

    expect(applied, isTrue);
    expect(ConfigurationService.instance.entities.label('table'), 'Cabana');
    expect(
      notifications,
      greaterThan(before),
      reason: 'applyRemoteIfNewer must notify so client UIs repaint',
    );
  });

  test('older snapshot is ignored (no downgrade, no extra notify)', () async {
    await ConfigurationService.instance.applyRemoteIfNewer(
      ConfigurationSnapshot.defaults(version: 50).copyWith(
        entities: EntityConfiguration.defaults().withLabel('order', 'Ticket'),
      ),
    );

    var notifications = 0;
    void listener() => notifications++;
    ConfigurationService.instance.addListener(listener);
    addTearDown(() => ConfigurationService.instance.removeListener(listener));

    final applied = await ConfigurationService.instance.applyRemoteIfNewer(
      ConfigurationSnapshot.defaults(version: 10).copyWith(
        entities: EntityConfiguration.defaults().withLabel('order', 'Order'),
      ),
    );

    expect(applied, isFalse);
    expect(ConfigurationService.instance.entities.label('order'), 'Ticket');
    expect(notifications, 0);
  });

  test('kitchen labels follow the pushed snapshot', () async {
    final applied = await ConfigurationService.instance.applyRemoteIfNewer(
      ConfigurationSnapshot.defaults(version: 60).copyWith(
        entities: EntityConfiguration.defaults()
            .withLabel('kitchen', 'Pantry')
            .withLabel('table', 'Cabana'),
      ),
    );

    expect(applied, isTrue);
    expect(ConfigurationService.instance.entities.label('kitchen'), 'Pantry');
    expect(ConfigurationService.instance.entities.label('table'), 'Cabana');
  });
}
