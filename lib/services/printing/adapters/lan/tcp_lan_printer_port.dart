import 'lan_printer_port.dart';
import 'tcp_lan_printer_port_stub.dart'
    if (dart.library.io) 'tcp_lan_printer_port_io.dart'
    as tcp;

/// Platform TCP/IP LAN printer port (dart:io Socket when available).
LanPrinterPort createTcpLanPrinterPort() => tcp.createTcpLanPrinterPort();

/// Shared singleton for production LAN adapters.
final LanPrinterPort defaultTcpLanPrinterPort = createTcpLanPrinterPort();
