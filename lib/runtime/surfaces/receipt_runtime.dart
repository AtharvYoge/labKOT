import 'package:flutter/widgets.dart';

import '../../models/billing/payment_method.dart';
import '../../models/configuration/configuration_sections.dart';
import '../../models/order_model.dart';
import '../../models/restaurant_table.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/date_time_formatter.dart';
import '../../utils/payment_uri_builder.dart';
import '../render_component.dart';
import '../render_context.dart';
import '../runtime_renderer.dart';

/// Receipt runtime — interprets [ReceiptConfiguration] into ordered blocks.
///
/// Widget path: Studio / preview.
/// Text path: plain string for [PrinterService] preview and print encoding.
class ReceiptRuntime {
  const ReceiptRuntime(this.renderer);

  final RuntimeRenderer renderer;

  static const surface = 'receipt';

  /// Maps receipt section names + show* flags into layout components.
  List<RenderComponent> parse(ReceiptConfiguration config) {
    final components = <RenderComponent>[];
    var order = 0;
    for (final section in config.sections) {
      final id = section.trim();
      if (id.isEmpty) continue;
      if (!_isSectionVisible(config, id)) continue;
      components.add(
        RenderComponent(
          id: id,
          type: 'receipt_block',
          visible: true,
          order: order++,
        ),
      );
    }
    return components;
  }

  List<Widget> build(RenderContext context, ReceiptConfiguration config) {
    return renderer.render(
      surface: surface,
      context: context,
      components: parse(config),
    );
  }

  List<RenderComponent> resolve(
    RenderContext context,
    ReceiptConfiguration config,
  ) {
    return renderer.resolveDefinitions(
      surface: surface,
      context: context,
      components: parse(config),
    );
  }

  /// Plain-text receipt for printers — section order/visibility from config.
  String buildText(
    RenderContext context,
    ReceiptConfiguration config, {
    required RestaurantTable table,
    required OrderModel order,
    required PaymentMethod paymentMethod,
    double? gstRate,
  }) {
    final defs = resolve(context, config);
    final rate = gstRate ?? (context.restaurant.taxPercent / 100.0);
    final tableLabel = context.entity('table');
    final orderLabel = context.entity('order');
    final billLabel = context.entity('bill');
    final title = context.branding.appName.trim().isNotEmpty
        ? context.branding.appName.trim()
        : 'Restaurant POS';
    final receiptTitle = (config.headerLabel?.trim().isNotEmpty == true)
        ? config.headerLabel!.trim().toUpperCase()
        : '$billLabel RECEIPT'.toUpperCase();

    final itemLines = order.items
        .map((item) {
          if (config.includePrices) {
            return '${item.name.padRight(18)} x${item.quantity}  ${CurrencyFormatter.format(item.lineTotal)}';
          }
          return '${item.quantity}x ${item.name}';
        })
        .join('\n');

    final buffer = StringBuffer();
    var wroteBanner = false;

    for (final component in defs) {
      switch (component.id) {
        case 'receipt.header':
          buffer.writeln('==============================');
          buffer.writeln(_center(title, 30));
          buffer.writeln(_center(receiptTitle, 30));
          buffer.writeln('==============================');
          wroteBanner = true;
        case 'receipt.logo':
          // Structural slot → print marker when an uploaded logo asset exists.
          // Bitmap bytes attach later via PrintDocument / EscPosLogoRenderer.
          if (context.restaurant.logoBase64?.isNotEmpty == true) {
            buffer.writeln('Logo: [image]');
          }
        case 'receipt.restaurantName':
          buffer.writeln(context.restaurant.name);
        case 'receipt.address':
          final address = context.restaurant.address.trim();
          if (address.isNotEmpty) buffer.writeln(address);
        case 'receipt.items':
          if (!wroteBanner) {
            buffer.writeln('==============================');
          }
          buffer.writeln('$tableLabel: ${table.number}');
          buffer.writeln('$orderLabel: ${order.orderId}');
          buffer.writeln(
            '$orderLabel Time: ${DateTimeFormatter.toDateAndTime(order.timestamp)}',
          );
          buffer.writeln(
            '$billLabel Requested: ${order.billRequestedAt != null ? DateTimeFormatter.toDateAndTime(order.billRequestedAt!) : '-'}',
          );
          buffer.writeln('------------------------------');
          buffer.writeln(itemLines);
          buffer.writeln('------------------------------');
        case 'receipt.totals':
          if (config.includePrices) {
            buffer.writeln('Subtotal: ${order.formattedTotal}');
            buffer.writeln(
              'TOTAL: ${order.formattedFinalTotal(rate: rate)}',
            );
          }
          if (config.includePaymentMethod) {
            buffer.writeln('Payment: ${paymentMethod.label}');
          }
        case 'receipt.tax':
          if (config.includePrices) {
            buffer.writeln(
              'GST (${(rate * 100).toStringAsFixed(0)}%): ${order.formattedGst(rate: rate)}',
            );
          }
        case 'receipt.qr':
          final payment = config.paymentQr;
          final hasAsset =
              context.restaurant.paymentQrBase64?.isNotEmpty == true;
          if (payment.mode == PaymentQrMode.asset && hasAsset) {
            buffer.writeln('Scan to pay');
            buffer.writeln('Pay: [QR image]');
            final fallbackUri = PaymentUriBuilder.build(
              restaurant: context.restaurant,
              config: payment,
              amount: payment.includeAmount
                  ? order.finalTotal(rate: rate)
                  : null,
              transactionNote: order.orderId,
            );
            if (fallbackUri != null) {
              buffer.writeln('Pay: $fallbackUri');
            }
          } else {
            final uri = PaymentUriBuilder.build(
              restaurant: context.restaurant,
              config: payment,
              amount: payment.includeAmount
                  ? order.finalTotal(rate: rate)
                  : null,
              transactionNote: order.orderId,
            );
            if (uri != null) {
              buffer.writeln('Scan to pay');
              buffer.writeln('Pay: $uri');
            }
          }
        case 'receipt.footer':
          final footer = context.restaurant.invoiceFooter.trim().isNotEmpty
              ? context.restaurant.invoiceFooter.trim()
              : 'Thank you. Visit again!';
          buffer.writeln('==============================');
          buffer.writeln(footer);
          buffer.writeln('==============================');
        default:
          break;
      }
    }

    // Preserve classic receipt rhythm: GST sits between subtotal and TOTAL.
    return _normalizeTotalsOrder(buffer.toString());
  }

  /// Moves a lone GST line between Subtotal and TOTAL when both exist.
  String _normalizeTotalsOrder(String raw) {
    final lines = raw.split('\n');
    final gstIndex = lines.indexWhere((l) => l.startsWith('GST ('));
    final subIndex = lines.indexWhere((l) => l.startsWith('Subtotal:'));
    final totalIndex = lines.indexWhere((l) => l.startsWith('TOTAL:'));
    if (gstIndex < 0 || subIndex < 0 || totalIndex < 0) return raw;
    if (gstIndex > subIndex && gstIndex < totalIndex) return raw;

    final gstLine = lines.removeAt(gstIndex);
    // Recompute total index after removal.
    final newTotal = lines.indexWhere((l) => l.startsWith('TOTAL:'));
    final newSub = lines.indexWhere((l) => l.startsWith('Subtotal:'));
    if (newSub >= 0 && newTotal > newSub) {
      lines.insert(newSub + 1, gstLine);
    } else {
      lines.add(gstLine);
    }
    return lines.join('\n');
  }

  String _center(String text, int width) {
    if (text.length >= width) return text;
    final pad = width - text.length;
    final left = pad ~/ 2;
    return '${' ' * left}$text';
  }

  bool _isSectionVisible(ReceiptConfiguration config, String section) {
    switch (section) {
      case 'logo':
        return config.showLogo;
      case 'address':
        return config.showAddress;
      case 'gst':
      case 'tax':
        return config.showGst;
      case 'qr':
        return config.showQr;
      case 'footer':
        return config.showFooter;
      default:
        return true;
    }
  }
}
