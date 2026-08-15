import 'dart:typed_data';

import 'lan_printer_port.dart';

/// Web / unsupported stub — TCP sockets are unavailable.
class UnsupportedTcpLanPrinterPort implements LanPrinterPort {
  @override
  Future<bool> isSupported() async => false;

  @override
  Future<void> open(
    LanPrinterEndpoint endpoint, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    throw StateError('LAN TCP printing is not supported on this platform');
  }

  @override
  Future<int> write(
    LanPrinterEndpoint endpoint,
    Uint8List bytes, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    throw StateError('LAN TCP printing is not supported on this platform');
  }

  @override
  Future<void> close(LanPrinterEndpoint endpoint) async {}

  @override
  Future<bool> probe(
    LanPrinterEndpoint endpoint, {
    Duration timeout = const Duration(seconds: 2),
  }) async =>
      false;
}

LanPrinterPort createTcpLanPrinterPort() => UnsupportedTcpLanPrinterPort();
