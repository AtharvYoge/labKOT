import 'package:flutter/widgets.dart';

import '../../models/configuration/configuration_sections.dart';
import '../../models/order_model.dart';
import '../../models/printing/print_document.dart';
import '../../models/restaurant_table.dart';
import '../../models/billing/payment_method.dart';
import '../../runtime/runtime.dart';
import '../configuration/configuration_service.dart';
import '../printing/adapters/printer_adapter.dart';
import '../printing/esc_pos_encoder.dart';
import '../printing/esc_pos_raster.dart';
import '../printing/print_document_builder.dart';

/// Receipt formatting service — layout only.
///
/// Composition comes from [ReceiptConfiguration] via [ReceiptRuntime.buildText].
/// Copy profiles overlay the same config — no second receipt formatter.
/// Step 7.1: [buildPrintDocument] / [buildEscPosBytes] encode that text.
/// QR / logo rendering select native ESC/POS vs raster from
/// [PrinterCapabilities] without changing Configuration schemas.
/// Hardware delivery stays on [PrintHistoryService] / [PrinterManagementService].
class PrinterService {
  PrinterService({
    RuntimeEngine? engine,
    PrintDocumentBuilder? documentBuilder,
    EscPosEncoder? encoder,
  })  : _engine = engine ?? RuntimeBootstrap.engine,
        _documentBuilder = documentBuilder ?? const PrintDocumentBuilder(),
        _encoder = encoder ?? EscPosEncoder();

  final RuntimeEngine _engine;
  final PrintDocumentBuilder _documentBuilder;
  final EscPosEncoder _encoder;

  /// Effective layout for this render (base ± optional [profile] overlay).
  ReceiptConfiguration resolveReceiptConfig({
    ReceiptConfiguration? receiptConfig,
    ReceiptCopyProfile? profile,
  }) {
    final base = receiptConfig ?? ConfigurationService.instance.receipt;
    if (profile == null) return base;
    return base.applyCopyProfile(profile);
  }

  /// Returns printable receipt text for preview/logging.
  String buildReceipt({
    required RestaurantTable table,
    required OrderModel order,
    required PaymentMethod paymentMethod,
    double? gstRate,
    ReceiptConfiguration? receiptConfig,
    ReceiptCopyProfile? profile,
  }) {
    RuntimeBootstrap.ensureInitialized();
    final configService = ConfigurationService.instance;
    final rate = gstRate ?? configService.taxRate;
    final effective = resolveReceiptConfig(
      receiptConfig: receiptConfig,
      profile: profile,
    );
    final context = RenderContext(
      snapshot: configService.snapshot,
      screenSize: const Size(80, 80),
      platform: TargetPlatform.android,
    );
    return _engine.receipt.buildText(
      context,
      effective,
      table: table,
      order: order,
      paymentMethod: paymentMethod,
      gstRate: rate,
    );
  }

  /// Transport-agnostic document from Receipt Runtime text.
  ///
  /// Attaches decoded logo / payment QR assets when [ReceiptConfiguration]
  /// visibility and restaurant Base64 fields allow.
  PrintDocument buildPrintDocument({
    required RestaurantTable table,
    required OrderModel order,
    required PaymentMethod paymentMethod,
    double? gstRate,
    ReceiptConfiguration? receiptConfig,
    ReceiptCopyProfile? profile,
  }) {
    final configService = ConfigurationService.instance;
    final effective = resolveReceiptConfig(
      receiptConfig: receiptConfig,
      profile: profile,
    );
    final qrBytes = effective.showQr
        ? EscPosRaster.decodeAssetBase64(
            configService.restaurant.paymentQrBase64,
          )
        : null;
    final logoBytes = effective.showLogo
        ? EscPosRaster.decodeAssetBase64(configService.restaurant.logoBase64)
        : null;
    return _documentBuilder.fromReceiptText(
      buildReceipt(
        table: table,
        order: order,
        paymentMethod: paymentMethod,
        gstRate: gstRate,
        receiptConfig: receiptConfig,
        profile: profile,
      ),
      qrImageBytes: qrBytes,
      logoImageBytes: logoBytes,
    );
  }

  /// ESC/POS command bytes — no printer I/O.
  ///
  /// Pass [capabilities] from the target [PrinterAdapter] so QR / logo select
  /// native vs raster correctly.
  List<int> buildEscPosBytes({
    required RestaurantTable table,
    required OrderModel order,
    required PaymentMethod paymentMethod,
    double? gstRate,
    PrinterCapabilities? capabilities,
    ReceiptConfiguration? receiptConfig,
    ReceiptCopyProfile? profile,
  }) {
    return _encoder.encode(
      buildPrintDocument(
        table: table,
        order: order,
        paymentMethod: paymentMethod,
        gstRate: gstRate,
        receiptConfig: receiptConfig,
        profile: profile,
      ),
      capabilities: capabilities,
    );
  }
}
