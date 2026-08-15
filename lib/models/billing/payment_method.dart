/// Cashier-selected payment method at billing counter.
enum PaymentMethod {
  cash,
  card,
  upi,
}

extension PaymentMethodX on PaymentMethod {
  String get label {
    switch (this) {
      case PaymentMethod.cash:
        return 'Cash';
      case PaymentMethod.card:
        return 'Card';
      case PaymentMethod.upi:
        return 'UPI';
    }
  }

  /// Parses billing / ledger payment strings (`cash`, `card`, `upi`).
  static PaymentMethod parse(
    String? raw, {
    PaymentMethod fallback = PaymentMethod.cash,
  }) {
    final key = raw?.trim().toLowerCase();
    if (key == null || key.isEmpty) return fallback;
    for (final value in PaymentMethod.values) {
      if (value.name == key) return value;
    }
    return fallback;
  }
}
