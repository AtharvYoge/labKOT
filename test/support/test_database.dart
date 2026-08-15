import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/services/cloud/cloud_backup_service.dart';
import 'package:restaurant_pos/services/configuration/configuration_service.dart';
import 'package:restaurant_pos/services/database/database_service.dart';
import 'package:restaurant_pos/services/hardware/device_fleet_service.dart';
import 'package:restaurant_pos/services/hardware/quikot_device_management_service.dart';
import 'package:restaurant_pos/services/hardware/quikot_event_sync_service.dart';
import 'package:restaurant_pos/services/network/websocket_service.dart';
import 'package:restaurant_pos/services/printing/kitchen_print_service.dart';
import 'package:restaurant_pos/services/printing/print_history_service.dart';
import 'package:restaurant_pos/services/printing/printer_management_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Isolates DB-backed tests from the shared on-disk `restaurant_pos.db`.
///
/// Call from `setUpAll` (and optionally each `setUp`) before any
/// [DatabaseService] / [OrderService] open. Uses an in-memory SQLite DB so
/// parallel test isolates do not contend on one file.
void configureTestDatabase() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  DatabaseService.useInMemoryForTests = true;
}

/// Flutter's test binding stubs [HttpClient] to HTTP 400. Restore a real
/// client so loopback LAN / WebSocket integration tests can reach the master.
void allowRealHttpClientsForTesting() {
  HttpOverrides.global = _PassthroughHttpOverrides();
}

class _PassthroughHttpOverrides extends HttpOverrides {}

/// Closes the singleton connection so the next open gets a fresh `:memory:` DB.
Future<void> resetTestDatabase() async {
  await CloudBackupService.instance.resetForTesting();
  await DatabaseService.instance.close();
  ConfigurationService.resetInstanceForTesting();
}

/// Resets Step 7.x print / QuiKOT / WS singletons for acceptance isolation.
void resetHardwareSingletonsForTesting() {
  PrinterManagementService.instance.resetForTesting();
  KitchenPrintService.instance.resetForTesting();
  PrintHistoryService.instance.resetForTesting();
  QuikotDeviceManagementService.instance.resetForTesting();
  QuikotEventSyncService.instance.resetForTesting();
  DeviceFleetService.instance.resetForTesting();
  WebSocketService.instance.resetForTesting();
}
