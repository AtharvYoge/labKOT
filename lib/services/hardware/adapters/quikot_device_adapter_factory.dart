import '../../../models/hardware/quikot_device_types.dart';
import 'quikot_device_adapter.dart';
import 'simulated_esp32_adapter.dart';

/// Builds stub QuiKOT adapters by transport label.
///
/// Real LAN/BLE/MQTT writers can replace these later without changing
/// [QuikotDeviceManagementService] call sites.
abstract final class QuikotDeviceAdapterFactory {
  static QuikotDeviceAdapter stubFor({
    required String id,
    required String displayName,
    required QuikotTransportKind transport,
    bool online = true,
  }) {
    return switch (transport) {
      QuikotTransportKind.simulated => SimulatedEsp32QuikotAdapter(
          id: id,
          displayName: displayName,
          online: online,
        ),
      QuikotTransportKind.lan => StubLanQuikotAdapter(
          id: id,
          displayName: displayName,
          online: online,
        ),
      QuikotTransportKind.ble => StubBleQuikotAdapter(
          id: id,
          displayName: displayName,
          online: online,
        ),
      QuikotTransportKind.mqtt => StubMqttQuikotAdapter(
          id: id,
          displayName: displayName,
          online: online,
        ),
    };
  }
}
