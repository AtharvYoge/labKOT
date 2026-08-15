import 'package:flutter/material.dart';

import '../../models/configuration/configuration_sections.dart';
import '../../utils/payment_uri_builder.dart';
import '../render_component.dart';
import '../render_context.dart';
import '../render_registry.dart';

/// Receipt block builders — used by [ReceiptRuntime] and Studio preview.
void registerReceiptBuilders(RenderRegistry registry) {
  registry.register('receipt.logo', _logoBuilder);
  registry.register('receipt.restaurantName', _restaurantNameBuilder);
  registry.register('receipt.header', _headerBuilder);
  registry.register('receipt.address', _addressBuilder);
  registry.register('receipt.items', _itemsBuilder);
  registry.register('receipt.totals', _totalsBuilder);
  registry.register('receipt.tax', _taxBuilder);
  registry.register('receipt.qr', _paymentBlockBuilder);
  registry.register('receipt.footer', _footerBuilder);
}

Widget _block({
  required String title,
  required String body,
  IconData? icon,
}) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 16),
          const SizedBox(width: 6),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.3,
                ),
              ),
              const SizedBox(height: 2),
              Text(body, style: const TextStyle(fontSize: 13)),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget _logoBuilder(RenderContext context, RenderComponent component) {
  final hasLogo = context.restaurant.logoBase64?.isNotEmpty == true;
  return _block(
    title: 'Logo',
    body: hasLogo ? '[logo]' : context.appDisplayName,
    icon: Icons.image_outlined,
  );
}

Widget _restaurantNameBuilder(RenderContext context, RenderComponent component) {
  return _block(
    title: 'Restaurant',
    body: context.restaurant.name,
    icon: Icons.storefront_outlined,
  );
}

Widget _headerBuilder(RenderContext context, RenderComponent component) {
  return _block(
    title: 'Header',
    body: context.appDisplayName,
    icon: Icons.title,
  );
}

Widget _addressBuilder(RenderContext context, RenderComponent component) {
  final address = context.restaurant.address.trim();
  return _block(
    title: 'Address',
    body: address.isEmpty ? '—' : address,
    icon: Icons.place_outlined,
  );
}

Widget _itemsBuilder(RenderContext context, RenderComponent component) {
  final items = context.extra['receiptItems'];
  final body = items is String && items.isNotEmpty ? items : '[line items]';
  return _block(
    title: 'Items',
    body: body,
    icon: Icons.list_alt,
  );
}

Widget _totalsBuilder(RenderContext context, RenderComponent component) {
  final totals = context.extra['receiptTotals'];
  final body = totals is String && totals.isNotEmpty ? totals : '[totals]';
  return _block(
    title: 'Totals',
    body: body,
    icon: Icons.calculate_outlined,
  );
}

Widget _taxBuilder(RenderContext context, RenderComponent component) {
  final tax = context.restaurant.taxPercent;
  return _block(
    title: 'Tax',
    body: '${tax.toStringAsFixed(tax.truncateToDouble() == tax ? 0 : 1)}%',
    icon: Icons.percent,
  );
}

Widget _paymentBlockBuilder(RenderContext context, RenderComponent component) {
  final payment = context.snapshot.receipt.paymentQr;
  final restaurant = context.restaurant;
  final hasAsset = restaurant.paymentQrBase64?.isNotEmpty == true;
  final uri = PaymentUriBuilder.build(
    restaurant: restaurant,
    config: payment,
  );

  final String body;
  if (payment.mode == PaymentQrMode.asset) {
    if (hasAsset) {
      body = uri != null ? '[QR asset] · $uri' : '[QR asset]';
    } else if (uri != null) {
      body = uri;
    } else {
      body = 'Upload QR in Restaurant · or set UPI VPA';
    }
  } else if (uri != null) {
    body = uri;
  } else {
    body = 'Set UPI VPA / payment URI in Restaurant';
  }

  return _block(
    title: 'Payment',
    body: body,
    icon: Icons.qr_code_2,
  );
}

Widget _footerBuilder(RenderContext context, RenderComponent component) {
  final footer = context.restaurant.invoiceFooter.trim();
  return _block(
    title: 'Footer',
    body: footer.isEmpty ? 'Thank you.' : footer,
    icon: Icons.notes_outlined,
  );
}
