/// Price display helpers for menu and billing screens.
class CurrencyFormatter {
  static String usd(double amount) => '\$${amount.toStringAsFixed(2)}';
}
