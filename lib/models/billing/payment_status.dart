/// Display-only status in billing UI (orders in queue are pending).
enum PaymentStatus {
  pending,
  paid,
}

extension PaymentStatusX on PaymentStatus {
  String get label {
    switch (this) {
      case PaymentStatus.pending:
        return 'Pending';
      case PaymentStatus.paid:
        return 'Paid';
    }
  }
}
