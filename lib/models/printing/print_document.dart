/// Intended print job surface (billing receipt or kitchen KOT).
enum PrintJobKind { receipt, kot }

extension PrintJobKindX on PrintJobKind {
  static PrintJobKind parse(String? raw) {
    for (final value in PrintJobKind.values) {
      if (value.name == raw) return value;
    }
    return PrintJobKind.receipt;
  }
}

/// Horizontal alignment for a text block on a thermal line.
enum PrintAlign { left, center, right }

/// One printable unit inside a [PrintDocument].
///
/// Transport-agnostic — no USB/Bluetooth/LAN bytes here; the ESC/POS encoder
/// turns these into command streams.
sealed class PrintBlock {
  const PrintBlock();
}

/// A single printable text line.
final class PrintTextLine extends PrintBlock {
  const PrintTextLine({
    required this.text,
    this.align = PrintAlign.left,
    this.bold = false,
    this.doubleHeight = false,
    this.doubleWidth = false,
  });

  final String text;
  final PrintAlign align;
  final bool bold;
  final bool doubleHeight;
  final bool doubleWidth;
}

/// Advance the paper by [lines] line feeds.
final class PrintFeed extends PrintBlock {
  const PrintFeed([this.lines = 1]);

  final int lines;
}

/// Full-width separator (character repeated to paper width).
final class PrintSeparator extends PrintBlock {
  const PrintSeparator({this.character = '-'});

  final String character;
}

/// Paper cut. [partial] maps to GS V partial vs full cut.
final class PrintCut extends PrintBlock {
  const PrintCut({this.partial = true});

  final bool partial;
}

/// QR / payment payload slot — encoder selects native ESC/POS QR or raster
/// from [PrinterCapabilities]. [payload] is a payment URI; [imageBytes] is an
/// optional uploaded asset (Payment Block asset mode).
final class PrintQrPlaceholder extends PrintBlock {
  const PrintQrPlaceholder({
    this.payload = '',
    this.imageBytes,
  });

  /// Payment URI (`upi://…`) or empty for asset-only jobs.
  final String payload;

  /// Decoded PNG/JPEG (or similar) for raster output when native QR is unused.
  final List<int>? imageBytes;

  bool get hasUri => payload.trim().isNotEmpty;

  bool get hasImage => imageBytes != null && imageBytes!.isNotEmpty;
}

/// Receipt logo slot — rasterized when [PrinterCapabilities.supportsBitmap].
final class PrintLogo extends PrintBlock {
  const PrintLogo({
    this.imageBytes,
    this.align = PrintAlign.center,
  });

  /// Decoded PNG/JPEG from [RestaurantConfiguration.logoBase64].
  final List<int>? imageBytes;

  final PrintAlign align;

  bool get hasImage => imageBytes != null && imageBytes!.isNotEmpty;
}

/// Transport-agnostic printable job built from Receipt Runtime (or other) text.
///
/// Not Flutter UI and not configuration — hardware transports only send the
/// bytes produced by an encoder from this document.
class PrintDocument {
  const PrintDocument({
    required this.blocks,
    this.charactersPerLine = 32,
    this.jobKind = PrintJobKind.receipt,
  });

  /// Ordered blocks to print.
  final List<PrintBlock> blocks;

  /// Typical thermal widths: 32 / 42 / 48 columns.
  final int charactersPerLine;

  final PrintJobKind jobKind;

  /// Builds a document from plain receipt text (e.g. [ReceiptRuntime.buildText]).
  ///
  /// Empty lines become feeds; `=` / `-` runs become separators; trailing feed
  /// + partial cut are appended for a complete job.
  factory PrintDocument.fromPlainText(
    String receiptText, {
    int charactersPerLine = 32,
    PrintJobKind jobKind = PrintJobKind.receipt,
    bool appendCut = true,
  }) {
    final blocks = <PrintBlock>[];
    final lines = receiptText.replaceAll('\r\n', '\n').split('\n');
    for (final line in lines) {
      if (line.isEmpty) {
        blocks.add(const PrintFeed());
        continue;
      }
      final trimmed = line.trim();
      if (_isSeparatorLine(trimmed)) {
        blocks.add(PrintSeparator(character: trimmed[0]));
        continue;
      }
      // Payment Block lines from ReceiptRuntime.buildText → QR placeholder.
      if (trimmed.startsWith('Pay: ')) {
        final payload = trimmed.substring(5).trim();
        if (payload == '[QR image]') {
          blocks.add(const PrintQrPlaceholder());
          continue;
        }
        if (_looksLikePaymentUri(payload)) {
          blocks.add(PrintQrPlaceholder(payload: payload));
          continue;
        }
      }
      // Logo section marker from ReceiptRuntime.buildText.
      if (trimmed == 'Logo: [image]' || trimmed == '[logo]') {
        blocks.add(const PrintLogo());
        continue;
      }
      final align = _inferAlign(line, charactersPerLine);
      blocks.add(
        PrintTextLine(
          text: align == PrintAlign.center ? trimmed : line.trimRight(),
          align: align,
        ),
      );
    }
    if (appendCut) {
      blocks.add(const PrintFeed(3));
      blocks.add(const PrintCut(partial: true));
    }
    return PrintDocument(
      blocks: List.unmodifiable(blocks),
      charactersPerLine: charactersPerLine,
      jobKind: jobKind,
    );
  }

  /// Attaches [imageBytes] to empty asset QR placeholders (Payment Block asset).
  PrintDocument attachingQrImage(List<int> imageBytes) {
    if (imageBytes.isEmpty) return this;
    final next = <PrintBlock>[
      for (final block in blocks)
        if (block is PrintQrPlaceholder &&
            !block.hasUri &&
            !block.hasImage)
          PrintQrPlaceholder(payload: block.payload, imageBytes: imageBytes)
        else
          block,
    ];
    return PrintDocument(
      blocks: List.unmodifiable(next),
      charactersPerLine: charactersPerLine,
      jobKind: jobKind,
    );
  }

  /// Attaches [imageBytes] to [PrintLogo] placeholders that lack image data.
  PrintDocument attachingLogoImage(List<int> imageBytes) {
    if (imageBytes.isEmpty) return this;
    final next = <PrintBlock>[
      for (final block in blocks)
        if (block is PrintLogo && !block.hasImage)
          PrintLogo(imageBytes: imageBytes, align: block.align)
        else
          block,
    ];
    return PrintDocument(
      blocks: List.unmodifiable(next),
      charactersPerLine: charactersPerLine,
      jobKind: jobKind,
    );
  }

  static bool _isSeparatorLine(String trimmed) {
    if (trimmed.length < 3) return false;
    final first = trimmed[0];
    if (first != '=' && first != '-') return false;
    for (var i = 1; i < trimmed.length; i++) {
      if (trimmed[i] != first) return false;
    }
    return true;
  }

  static bool _looksLikePaymentUri(String value) {
    final v = value.toLowerCase();
    return v.startsWith('upi://') ||
        v.startsWith('http://') ||
        v.startsWith('https://');
  }

  /// Prefer ESC/POS center when the line is space-padded near mid-width.
  static PrintAlign _inferAlign(String line, int width) {
    final trimmed = line.trim();
    if (trimmed.isEmpty || !line.startsWith(' ')) return PrintAlign.left;
    final leftPad = line.length - line.trimLeft().length;
    final rightPad = line.length - line.trimRight().length;
    if (leftPad > 0 && (rightPad > 0 || leftPad >= (width - trimmed.length) ~/ 2)) {
      return PrintAlign.center;
    }
    return PrintAlign.left;
  }
}
