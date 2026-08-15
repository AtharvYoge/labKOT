import '../models/configuration/configuration_sections.dart';

/// Builds configuration-driven payment URIs (UPI and overrides).
///
/// Used by [ReceiptRuntime] / print encoding — not printer-transport specific.
abstract final class PaymentUriBuilder {
  /// Returns a payment URI, or null when restaurant payment identity is unset.
  ///
  /// Prefer [RestaurantConfiguration.paymentUri] when set; otherwise assemble
  /// `upi://pay?pa=…&pn=…&am=…&cu=…&tn=…` from UPI fields + [PaymentQrConfig].
  static String? build({
    required RestaurantConfiguration restaurant,
    PaymentQrConfig config = const PaymentQrConfig(),
    double? amount,
    String? transactionNote,
  }) {
    final override = restaurant.paymentUri?.trim();
    if (override != null && override.isNotEmpty) {
      return override;
    }

    // Asset mode may still expose a URI when VPA fields exist (text fallback).
    final pa = restaurant.upiPa?.trim() ?? '';
    if (pa.isEmpty) return null;

    final params = <String, String>{'pa': pa};
    final pn = restaurant.upiPn?.trim() ?? '';
    if (pn.isNotEmpty) params['pn'] = pn;

    if (config.includeAmount && amount != null && amount > 0) {
      params['am'] = amount.toStringAsFixed(2);
    }

    final cu = config.currencyCode.trim().isEmpty
        ? restaurant.currencyCode.trim()
        : config.currencyCode.trim();
    if (cu.isNotEmpty) params['cu'] = cu;

    final tn = (transactionNote ?? config.note)?.trim() ?? '';
    if (tn.isNotEmpty) params['tn'] = tn;

    final query = params.entries
        .map(
          (e) =>
              '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}',
        )
        .join('&');
    return 'upi://pay?$query';
  }

  static bool looksLikeUri(String value) {
    final v = value.trim().toLowerCase();
    return v.startsWith('upi://') ||
        v.startsWith('http://') ||
        v.startsWith('https://');
  }
}
