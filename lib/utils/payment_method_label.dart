import '../models/billing/payment_method.dart';

/// Display label for a ledger payment_method string.
///
/// Known enum values use [PaymentMethodX.label]; unknown methods render safely.
String paymentMethodLabel(String method) {
  final key = method.trim();
  if (key.isEmpty) return 'Unknown';
  for (final value in PaymentMethod.values) {
    if (value.name == key) return value.label;
  }
  if (key.length == 1) return key.toUpperCase();
  return '${key[0].toUpperCase()}${key.substring(1)}';
}
