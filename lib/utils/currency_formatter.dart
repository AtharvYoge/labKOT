/// Central money display for LabKOT.
///
/// Numeric amounts stay as [double] in models/DB. This class only formats
/// strings for UI and receipts. Default restaurant currency is INR.
class CurrencyFormatter {
  CurrencyFormatter._();

  /// Active restaurant currency (swap later for multi-currency venues).
  static RestaurantCurrency currency = RestaurantCurrency.inr;

  /// Formats [amount] using [currency] (defaults to [CurrencyFormatter.currency]).
  ///
  /// INR examples: `₹1,250.00`, `₹48,500.00`, `₹1,25,000.00`
  static String format(
    double amount, {
    RestaurantCurrency? currency,
  }) {
    final code = currency ?? CurrencyFormatter.currency;
    final negative = amount < 0;
    final abs = amount.abs();
    final fixed = abs.toStringAsFixed(2);
    final parts = fixed.split('.');
    final grouped = code.useIndianGrouping
        ? _groupIndian(parts[0])
        : _groupWestern(parts[0]);
    final sign = negative ? '-' : '';
    return '$sign${code.symbol}$grouped.${parts[1]}';
  }

  /// Western grouping helper (e.g. USD) for future restaurant config.
  static String formatUsd(double amount) =>
      format(amount, currency: RestaurantCurrency.usd);

  /// @nodoc Backward-compatible alias — prefer [format].
  static String usd(double amount) => format(amount);

  /// Indian grouping: last 3 digits, then pairs (e.g. 12,34,567).
  static String _groupIndian(String digits) {
    if (digits.length <= 3) return digits;
    final last3 = digits.substring(digits.length - 3);
    var rest = digits.substring(0, digits.length - 3);
    final chunks = <String>[];
    while (rest.length > 2) {
      chunks.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) chunks.insert(0, rest);
    return [...chunks, last3].join(',');
  }

  /// Western thousands grouping: 1,234,567.
  static String _groupWestern(String digits) {
    if (digits.length <= 3) return digits;
    final buffer = StringBuffer();
    var count = 0;
    for (var i = digits.length - 1; i >= 0; i--) {
      if (count > 0 && count % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(digits[i]);
      count++;
    }
    return buffer.toString().split('').reversed.join();
  }
}

/// Supported display currencies (presentation only).
enum RestaurantCurrency {
  /// Indian Rupee — default for LabKOT.
  inr(code: 'INR', symbol: '₹', useIndianGrouping: true),

  /// US Dollar — available for future restaurant config.
  usd(code: 'USD', symbol: '\$', useIndianGrouping: false);

  const RestaurantCurrency({
    required this.code,
    required this.symbol,
    required this.useIndianGrouping,
  });

  final String code;
  final String symbol;
  final bool useIndianGrouping;
}
