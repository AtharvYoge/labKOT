import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/configuration/configuration_snapshot.dart';
import 'package:restaurant_pos/models/order_item.dart';
import 'package:restaurant_pos/models/order_status.dart';
import 'package:restaurant_pos/models/sale.dart';
import 'package:restaurant_pos/models/sale_item.dart';
import 'package:restaurant_pos/models/table_status.dart';
import 'package:restaurant_pos/services/cloud/cloud_backup_client.dart';
import 'package:restaurant_pos/services/cloud/cloud_backup_models.dart';
import 'package:restaurant_pos/services/cloud/cloud_backup_service.dart';
import 'package:restaurant_pos/services/configuration/configuration_service.dart';
import 'package:restaurant_pos/services/database/cloud_backup_outbox_repository.dart';
import 'package:restaurant_pos/services/database/database_service.dart';
import 'package:restaurant_pos/services/order_service.dart';

import 'support/test_database.dart';

Sale _sale({String id = 'sale_1'}) {
  return Sale(
    saleId: id,
    orderId: 'ord-1',
    tableNumber: 4,
    paidAt: DateTime(2026, 8, 6, 21, 0),
    paidDate: '2026-08-06',
    paymentMethod: 'cash',
    subtotal: 100,
    taxAmount: 5,
    taxRate: 0.05,
    grandTotal: 105,
    itemCount: 1,
    lineCount: 1,
    items: const [
      SaleItem(
        name: 'Tea',
        quantity: 1,
        unitPrice: 100,
        lineTotal: 100,
      ),
    ],
  );
}

void main() {
  group('Sale JSON', () {
    test('round-trips sale and items for cloud payload', () {
      final original = _sale();
      final restored = Sale.fromJson(original.toJson());
      expect(restored.saleId, original.saleId);
      expect(restored.grandTotal, original.grandTotal);
      expect(restored.items, hasLength(1));
      expect(restored.items.single.name, 'Tea');
    });
  });

  group('FeatureConfiguration cloudBackup', () {
    test('knownKeys includes cloudBackup default false', () {
      final defaults = ConfigurationSnapshot.defaults().features;
      expect(defaults.flags.containsKey('cloudBackup'), isTrue);
      expect(defaults.isEnabled('cloudBackup'), isFalse);
    });
  });

  group('CloudBackupOutboxRepository', () {
    setUpAll(configureTestDatabase);

    setUp(() async {
      await resetTestDatabase();
      await DatabaseService.instance.database;
    });

    test('enqueue fetchPending markAcked', () async {
      final repo = CloudBackupOutboxRepository();
      await repo.enqueue(
        id: 'sale-sale_1',
        kind: CloudBackupKind.sale,
        payloadJson: '{"sale_id":"sale_1"}',
      );
      expect(await repo.countPending(), 1);
      final pending = await repo.fetchPending();
      expect(pending, hasLength(1));
      expect(pending.single.kind, CloudBackupKind.sale);

      await repo.markAcked(pending.single.id);
      expect(await repo.countPending(), 0);
    });

    test('ensureMeta persists device id', () async {
      final repo = CloudBackupOutboxRepository();
      final meta = await repo.ensureMeta(deviceId: 'device-test');
      expect(meta.deviceId, 'device-test');
      final again = await repo.readMeta();
      expect(again.deviceId, 'device-test');
    });

    test('schema v7 creates location meta without wiping sales', () async {
      expect(DatabaseService.dbVersion, 9);
      final db = await DatabaseService.instance.database;
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table'",
      );
      final names = tables.map((r) => r['name']).toSet();
      expect(names, contains('cloud_backup_outbox'));
      expect(names, contains('cloud_backup_meta'));
      expect(names, contains('sales'));
      expect(names, contains('orders'));
      final cols = await db.rawQuery('PRAGMA table_info(configuration_meta)');
      final colNames = cols.map((r) => r['name']).toSet();
      expect(colNames, contains('location_id'));
      expect(colNames, contains('brand_configuration_version'));
      expect(colNames, contains('location_configuration_version'));
    });
  });

  group('CloudBackupService uploads', () {
    late MemoryCloudBackupClient client;

    setUpAll(configureTestDatabase);

    setUp(() async {
      await resetTestDatabase();
      client = MemoryCloudBackupClient();

      await ConfigurationService.instance.initialize(isOwner: true);
      // Attach client before enabling the flag so the config enqueue can drain.
      final backup = CloudBackupService.instance;
      backup.useClient(client);
      await backup.start(isMaster: true);

      await ConfigurationService.instance.updateFeatures(
        ConfigurationService.instance.features.withFlag('cloudBackup', true),
      );
      await backup.flushOnce();
    });

    tearDown(() async {
      await CloudBackupService.instance.resetForTesting();
    });

    test('feature flag off skips network uploads', () async {
      await ConfigurationService.instance.updateFeatures(
        ConfigurationService.instance.features.withFlag('cloudBackup', false),
      );
      await CloudBackupService.instance.enqueueSale(_sale(id: 'sale_off'));
      await CloudBackupService.instance.flushOnce();
      expect(client.putSaleCount, 0);
    });

    test('uploads sale idempotently by sale_id', () async {
      // Drain any config rows from enabling the flag.
      await CloudBackupService.instance.flushOnce();
      final sale = _sale(id: 'sale_dup');
      await CloudBackupService.instance.enqueueSale(sale);
      await CloudBackupService.instance.flushOnce();
      expect(client.putSaleCount, 1);

      await CloudBackupService.instance.enqueueSale(sale);
      await CloudBackupService.instance.flushOnce();
      expect(client.sales, hasLength(1));
      expect(client.putSaleCount, 1);
    });

    test('config upload is version-gated (conflict-safe)', () async {
      final local = ConfigurationService.instance.snapshot;
      await CloudBackupService.instance.enqueueConfiguration(local);
      await CloudBackupService.instance.flushOnce();
      expect(client.putConfigurationCount, greaterThanOrEqualTo(1));
      final uploadedVersion = client.configuration!.configurationVersion;

      final putsBefore = client.putConfigurationCount;
      await CloudBackupService.instance.enqueueConfiguration(local);
      await CloudBackupService.instance.flushOnce();
      // Equal version: Memory client does not increment put count.
      expect(client.putConfigurationCount, putsBefore);
      expect(client.configuration!.configurationVersion, uploadedVersion);

      client.configuration = CloudConfigEnvelope(
        deviceId: 'other',
        snapshot: ConfigurationSnapshot.defaults(
          version: uploadedVersion + 10,
        ),
        uploadedAt: DateTime.now(),
      );
      final before = client.putConfigurationCount;
      await CloudBackupService.instance.enqueueConfiguration(local);
      await CloudBackupService.instance.flushOnce();
      expect(client.putConfigurationCount, before);
      expect(
        client.configuration!.configurationVersion,
        uploadedVersion + 10,
      );
    });

    test('failed upload keeps outbox pending then retries', () async {
      await CloudBackupService.instance.flushOnce();
      final putsBefore = client.putSaleCount;
      client.failNext(message: 'offline');
      await CloudBackupService.instance.enqueueSale(_sale(id: 'sale_fail'));
      await CloudBackupService.instance.flushOnce();
      expect(client.putSaleCount, putsBefore);
      expect(CloudBackupService.instance.status.pendingCount, greaterThan(0));

      await CloudBackupService.instance.flushOnce();
      expect(client.putSaleCount, putsBefore + 1);
      expect(CloudBackupService.instance.status.pendingCount, 0);
    });

    test('restoreConfigurationIfNewer applies only higher cloud version',
        () async {
      final current = ConfigurationService.instance.configurationVersion;
      client.configuration = CloudConfigEnvelope(
        deviceId: 'cloud',
        snapshot: ConfigurationSnapshot.defaults(version: current + 3)
            .copyWith(
          restaurant: ConfigurationService.instance.restaurant
              .copyWith(name: 'Restored Cafe'),
        ),
        uploadedAt: DateTime.now(),
      );
      final applied =
          await CloudBackupService.instance.restoreConfigurationIfNewer();
      expect(applied, isTrue);
      expect(ConfigurationService.instance.restaurant.name, 'Restored Cafe');
      expect(
        ConfigurationService.instance.configurationVersion,
        current + 3,
      );
    });
  });

  group('CloudBackupService payment hook', () {
    late MemoryCloudBackupClient client;

    setUpAll(configureTestDatabase);

    setUp(() async {
      await resetTestDatabase();
      client = MemoryCloudBackupClient();
    });

    tearDown(() async {
      await CloudBackupService.instance.resetForTesting();
    });

    test('completePayment enqueues and uploads sale when enabled', () async {
      final service =
          OrderService.local(enablePolling: false, resetOnStart: true);
      await service.initialized;
      await ConfigurationService.instance.updateFeatures(
        ConfigurationService.instance.features.withFlag('cloudBackup', true),
      );
      CloudBackupService.instance.useClient(client);
      await CloudBackupService.instance.start(isMaster: true);

      await service.addOrder(
        tableNumber: 5,
        items: const [OrderItem(name: 'Soup', quantity: 1, unitPrice: 50)],
      );
      final orderId = service.orders.first.orderId;
      await service.updateKitchenStatus(orderId, OrderStatus.ready);
      await service.markFoodDelivered(5);
      await service.markBillRequested(5);
      expect(service.statusForTable(5), TableStatus.billing);

      await service.completePayment(5, paymentMethod: 'cash');
      expect(service.orders, isEmpty);
      expect(service.statusForTable(5), TableStatus.available);

      await CloudBackupService.instance.flushOnce();
      expect(client.putSaleCount, 1);
      expect(client.sales.values.single['table_number'], 5);
      service.dispose();
    });
  });
}
