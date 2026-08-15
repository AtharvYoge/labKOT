import '../../models/printing/print_document.dart';

/// Adapts Receipt Runtime plain text into a [PrintDocument].
///
/// Section order and visibility stay in [ReceiptRuntime.buildText] /
/// [ReceiptConfiguration] — this layer only structures finished text for
/// encoding (Payment Block `Pay:` → [PrintQrPlaceholder], `Logo: [image]` →
/// [PrintLogo]). No printer I/O.
class PrintDocumentBuilder {
  const PrintDocumentBuilder({this.charactersPerLine = 32});

  final int charactersPerLine;

  /// Converts [ReceiptRuntime.buildText] (or any receipt plain text) output.
  ///
  /// When [qrImageBytes] / [logoImageBytes] are set, matching placeholders
  /// receive the assets for capability-aware raster encoding.
  PrintDocument fromReceiptText(
    String receiptText, {
    PrintJobKind jobKind = PrintJobKind.receipt,
    bool appendCut = true,
    List<int>? qrImageBytes,
    List<int>? logoImageBytes,
  }) {
    var doc = PrintDocument.fromPlainText(
      receiptText,
      charactersPerLine: charactersPerLine,
      jobKind: jobKind,
      appendCut: appendCut,
    );
    if (qrImageBytes != null && qrImageBytes.isNotEmpty) {
      doc = doc.attachingQrImage(qrImageBytes);
    }
    if (logoImageBytes != null && logoImageBytes.isNotEmpty) {
      doc = doc.attachingLogoImage(logoImageBytes);
    }
    return doc;
  }
}
