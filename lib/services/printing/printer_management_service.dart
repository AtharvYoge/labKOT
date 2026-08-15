import 'package:flutter/foundation.dart';

import '../../models/printing/print_document.dart';
import '../../models/printing/printer_types.dart';
import 'adapters/bluetooth/bluetooth_printer_port.dart';
import 'adapters/lan/lan_printer_port.dart';
import 'adapters/printer_adapter.dart';
import 'adapters/printer_adapter_factory.dart';
import 'adapters/printer_adapter_registry.dart';
import 'adapters/usb/usb_printer_port.dart';
import 'esc_pos_cash_drawer.dart';
import 'esc_pos_encoder.dart';
import 'print_history_service.dart';

/// Encoded test page plus adapter delivery outcome.
class DeliveredTestPrintResult {
  const DeliveredTestPrintResult({
    required this.encoded,
    required this.delivery,
  });

  final TestPrintResult encoded;
  final PrinterWriteResult delivery;

  int get byteCount => encoded.byteCount;
  bool get accepted => delivery.accepted;
}

/// Transport-agnostic printer discovery & management.
///
/// Preferences persist via [ConfigurationService] / Studio draft. Live
/// discovery, status, and adapters are session-cached here. USB uses
/// platform USB host; LAN uses TCP/IP; Bluetooth uses Classic SPP.
class PrinterManagementService extends ChangeNotifier {
  PrinterManagementService({
    EscPosEncoder? encoder,
    PrinterAdapterRegistry? registry,
    UsbPrinterPort? usbPort,
    LanPrinterPort? lanPort,
    BluetoothPrinterPort? bluetoothPort,
    PrintHistoryService? history,
  })  : _encoder = encoder ?? EscPosEncoder(),
        _registry = registry ?? PrinterAdapterRegistry(),
        _usbPort = usbPort,
        _lanPort = lanPort,
        _bluetoothPort = bluetoothPort,
        _historyOverride = history;

  static final PrinterManagementService instance = PrinterManagementService();

  final EscPosEncoder _encoder;
  final PrinterAdapterRegistry _registry;
  final UsbPrinterPort? _usbPort;
  final LanPrinterPort? _lanPort;
  final BluetoothPrinterPort? _bluetoothPort;
  final PrintHistoryService? _historyOverride;
  final List<DiscoveredPrinter> _discovered = [];
  bool _discovering = false;

  PrintHistoryService get _history =>
      _historyOverride ?? PrintHistoryService.instance;

  List<DiscoveredPrinter> get discovered => List.unmodifiable(_discovered);
  bool get isDiscovering => _discovering;
  PrinterAdapterRegistry get adapters => _registry;

  /// Discovers platform USB / Bluetooth printers.
  ///
  /// Simulated devices are debug/test only so a pilot Discover list cannot
  /// mark stub printers as Ready.
  Future<List<DiscoveredPrinter>> discover() async {
    _discovering = true;
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 40));
    final now = DateTime.now();
    final devices = <DiscoveredPrinter>[
      if (kDebugMode) ...[
        DiscoveredPrinter(
          id: 'sim-receipt-1',
          displayName: 'Simulated Receipt Printer',
          transport: PrinterTransportKind.simulated,
          status: PrinterStatus.ready,
          suggestedRole: PrinterRole.receipt,
          charactersPerLine: 32,
          discoveredAt: now,
        ),
        DiscoveredPrinter(
          id: 'sim-kitchen-1',
          displayName: 'Simulated Kitchen Printer',
          transport: PrinterTransportKind.simulated,
          status: PrinterStatus.ready,
          suggestedRole: PrinterRole.kitchen,
          charactersPerLine: 32,
          discoveredAt: now,
        ),
        DiscoveredPrinter(
          id: 'sim-lan-offline',
          displayName: 'LAN Printer (offline)',
          transport: PrinterTransportKind.lan,
          status: PrinterStatus.offline,
          suggestedRole: PrinterRole.receipt,
          charactersPerLine: 42,
          discoveredAt: now,
          host: '192.0.2.1',
          port: LanPrinterEndpoint.defaultPort,
        ),
      ],
    ];

    final usbDevices = await PrinterAdapterFactory.listUsbDevices(
      port: _usbPort,
    );
    for (final usb in usbDevices) {
      if (usb.deviceId.isEmpty) continue;
      devices.add(
        DiscoveredPrinter(
          id: usb.deviceId,
          displayName: usb.displayName,
          transport: PrinterTransportKind.usb,
          status: usb.hasPermission
              ? PrinterStatus.ready
              : PrinterStatus.unknown,
          suggestedRole: PrinterRole.receipt,
          charactersPerLine: 32,
          discoveredAt: now,
        ),
      );
    }

    if (kDebugMode && usbDevices.isEmpty) {
      devices.add(
        DiscoveredPrinter(
          id: 'sim-usb-1',
          displayName: 'USB Printer (no device)',
          transport: PrinterTransportKind.usb,
          status: PrinterStatus.offline,
          suggestedRole: PrinterRole.receipt,
          charactersPerLine: 32,
          discoveredAt: now,
        ),
      );
    }

    final btDevices = await PrinterAdapterFactory.listBluetoothDevices(
      port: _bluetoothPort,
    );
    for (final bt in btDevices) {
      if (bt.address.isEmpty) continue;
      devices.add(
        DiscoveredPrinter(
          id: bt.deviceId,
          displayName: bt.displayName,
          transport: PrinterTransportKind.bluetooth,
          status: bt.bonded ? PrinterStatus.ready : PrinterStatus.unknown,
          suggestedRole: PrinterRole.kitchen,
          charactersPerLine: 32,
          discoveredAt: now,
          bluetoothAddress: bt.address.toUpperCase(),
        ),
      );
    }

    if (kDebugMode && btDevices.isEmpty) {
      devices.add(
        DiscoveredPrinter(
          id: 'sim-bt-1',
          displayName: 'Bluetooth Printer (no device)',
          transport: PrinterTransportKind.bluetooth,
          status: PrinterStatus.offline,
          suggestedRole: PrinterRole.kitchen,
          charactersPerLine: 32,
          discoveredAt: now,
        ),
      );
    }

    _discovered
      ..clear()
      ..addAll(devices);
    // Keep live adapters across rediscovery — replacing them dropped
    // mid-shift connections and stuck 400ms discovery timeouts on delivery.
    for (final device in devices) {
      _registry.putIfAbsent(
        device.id,
        () => PrinterAdapterFactory.create(
          id: device.id,
          displayName: device.displayName,
          transport: device.transport,
          online: device.status != PrinterStatus.offline &&
              device.status != PrinterStatus.error,
          charactersPerLine: device.charactersPerLine,
          usbPort: _usbPort,
          platformDeviceId: device.id,
          lanPort: _lanPort,
          host: device.host,
          port: device.port,
          bluetoothPort: _bluetoothPort,
          bluetoothAddress: device.bluetoothAddress,
        ),
      );
    }
    _discovering = false;
    notifyListeners();
    return discovered;
  }

  DiscoveredPrinter? discoveredById(String id) {
    for (final printer in _discovered) {
      if (printer.id == id) return printer;
    }
    return null;
  }

  /// Ensures an adapter exists for a saved / discovered printer id.
  PrinterAdapter ensureAdapter({
    required String id,
    required String displayName,
    required PrinterTransportKind transport,
    int charactersPerLine = 32,
    bool online = true,
    String? platformDeviceId,
    String? host,
    int? port,
    String? bluetoothAddress,
    Duration? connectTimeout,
    Duration? writeTimeout,
    int? maxReconnectAttempts,
  }) {
    return _registry.putIfAbsent(
      id,
      () => PrinterAdapterFactory.create(
        id: id,
        displayName: displayName,
        transport: transport,
        online: online,
        charactersPerLine: charactersPerLine,
        usbPort: _usbPort,
        platformDeviceId: platformDeviceId ?? id,
        lanPort: _lanPort,
        host: host,
        port: port,
        bluetoothPort: _bluetoothPort,
        bluetoothAddress: bluetoothAddress,
        connectTimeout: connectTimeout,
        writeTimeout: writeTimeout,
        maxReconnectAttempts: maxReconnectAttempts,
      ),
    );
  }

  /// Convenience for [SavedPrinter] entries from [PrinterPreferences].
  PrinterAdapter ensureAdapterFor(SavedPrinter printer, {bool? online}) {
    return ensureAdapter(
      id: printer.id,
      displayName: printer.displayName,
      transport: printer.transport,
      charactersPerLine: printer.charactersPerLine,
      online: online ?? true,
      host: printer.host,
      port: printer.port ??
          (printer.transport == PrinterTransportKind.lan
              ? LanPrinterEndpoint.defaultPort
              : null),
      bluetoothAddress: printer.bluetoothAddress,
    );
  }

  PrinterAdapter? adapterFor(String printerId) => _registry[printerId];

  /// Live status: prefer adapter probe cache via discovery, else adapter state.
  PrinterStatus statusOf(String printerId) {
    final discovered = discoveredById(printerId);
    if (discovered != null) return discovered.status;
    final adapter = _registry[printerId];
    if (adapter == null) return PrinterStatus.unknown;
    return switch (adapter.connectionState) {
      PrinterConnectionState.connected => PrinterStatus.ready,
      PrinterConnectionState.error => PrinterStatus.error,
      PrinterConnectionState.connecting ||
      PrinterConnectionState.disconnecting =>
        PrinterStatus.busy,
      PrinterConnectionState.disconnected => PrinterStatus.unknown,
    };
  }

  PrinterCapabilities? capabilitiesOf(String printerId) {
    return _registry[printerId]?.capabilities;
  }

  PrinterConnectionState? connectionStateOf(String printerId) {
    return _registry[printerId]?.connectionState;
  }

  Future<void> connect(String printerId) async {
    final adapter = _requireAdapter(printerId);
    await adapter.connect();
    notifyListeners();
  }

  Future<void> disconnect(String printerId) async {
    final adapter = _requireAdapter(printerId);
    await adapter.disconnect();
    notifyListeners();
  }

  /// Delivers already-encoded ESC/POS bytes through the printer adapter.
  Future<PrinterWriteResult> deliverEscPos({
    required String printerId,
    required List<int> bytes,
    bool connectIfNeeded = true,
  }) async {
    final adapter = _requireAdapter(printerId);
    if (connectIfNeeded && !adapter.connectionState.isConnected) {
      await adapter.connect();
      notifyListeners();
    }
    final result = await adapter.write(bytes);
    notifyListeners();
    return result;
  }

  /// Opens the cash drawer via capability-aware `ESC p` pulse.
  ///
  /// No-op (unsupported result) when [PrinterCapabilities.supportsCashDrawer]
  /// is false. Does not alter receipt layout / Runtime.
  Future<CashDrawerResult> openCashDrawer({
    required String printerId,
    CashDrawerPulse pulse = CashDrawerPulse.standard,
    bool connectIfNeeded = true,
  }) async {
    final adapter = _requireAdapter(printerId);
    if (!adapter.capabilities.supportsCashDrawer) {
      return CashDrawerResult(
        accepted: false,
        byteCount: 0,
        wasStub: adapter.capabilities.isStub,
        unsupported: true,
        message:
            'Cash drawer not supported by ${adapter.displayName} (${adapter.transport.label})',
      );
    }
    final bytes = EscPosCashDrawer.pulseJob(pulse);
    final delivery = await deliverEscPos(
      printerId: printerId,
      bytes: bytes,
      connectIfNeeded: connectIfNeeded,
    );
    return CashDrawerResult(
      accepted: delivery.accepted,
      byteCount: delivery.byteCount,
      wasStub: delivery.wasStub,
      unsupported: false,
      message: delivery.accepted
          ? 'Cash drawer pulse (${pulse.pin.label}) · ${delivery.byteCount} bytes'
          : (delivery.message ?? 'Cash drawer pulse rejected'),
    );
  }

  /// Builds ESC/POS cash-drawer pulse bytes — no adapter write.
  List<int> cashDrawerPulseBytes({
    CashDrawerPulse pulse = CashDrawerPulse.standard,
  }) =>
      EscPosCashDrawer.pulseJob(pulse);

  /// Builds ESC/POS test-page bytes — no adapter write.
  TestPrintResult testPrint({
    required String printerId,
    required String displayName,
    PrintJobKind jobKind = PrintJobKind.receipt,
    int charactersPerLine = 32,
  }) {
    final roleLabel =
        jobKind == PrintJobKind.kot ? 'KITCHEN / KOT' : 'RECEIPT';
    final text = StringBuffer()
      ..writeln('==============================')
      ..writeln('       LabKOT TEST PRINT')
      ..writeln('==============================')
      ..writeln('Printer: $displayName')
      ..writeln('Role: $roleLabel')
      ..writeln('Id: $printerId')
      ..writeln('------------------------------')
      ..writeln('USB / LAN / Bluetooth deliver ESC/POS.')
      ..writeln('==============================');
    final document = PrintDocument.fromPlainText(
      text.toString(),
      charactersPerLine: charactersPerLine,
      jobKind: jobKind,
    );
    final bytes = _encoder.encode(document);
    return TestPrintResult(
      printerId: printerId,
      displayName: displayName,
      textPreview: text.toString(),
      bytes: bytes,
      jobKind: jobKind,
    );
  }

  /// Encode test page then deliver via the printer's adapter.
  Future<DeliveredTestPrintResult> testPrintAndDeliver({
    required String printerId,
    required String displayName,
    required PrinterTransportKind transport,
    PrintJobKind jobKind = PrintJobKind.receipt,
    int charactersPerLine = 32,
    bool online = true,
    String? host,
    int? port,
    String? bluetoothAddress,
  }) async {
    ensureAdapter(
      id: printerId,
      displayName: displayName,
      transport: transport,
      charactersPerLine: charactersPerLine,
      online: online,
      host: host,
      port: port,
      bluetoothAddress: bluetoothAddress,
    );
    final encoded = testPrint(
      printerId: printerId,
      displayName: displayName,
      jobKind: jobKind,
      charactersPerLine: charactersPerLine,
    );
    final delivery = await deliverEscPos(
      printerId: printerId,
      bytes: encoded.bytes,
    );
    _history.recordTestPrint(
      encoded: encoded,
      accepted: delivery.accepted,
      lastError: delivery.accepted ? null : delivery.message,
    );
    return DeliveredTestPrintResult(encoded: encoded, delivery: delivery);
  }

  PrinterAdapter _requireAdapter(String printerId) {
    final adapter = _registry[printerId];
    if (adapter == null) {
      throw StateError(
        'No printer adapter for "$printerId". Discover or ensureAdapter first.',
      );
    }
    return adapter;
  }

  @visibleForTesting
  void resetForTesting() {
    _discovered.clear();
    _discovering = false;
    _registry.clear();
  }
}
