import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/utils/currency_formatter.dart';

void main() {
  tearDown(() {
    CurrencyFormatter.currency = RestaurantCurrency.inr;
  });

  group('CurrencyFormatter INR', () {
    test('formats small amounts with rupee symbol', () {
      expect(CurrencyFormatter.format(20), '₹20.00');
      expect(CurrencyFormatter.format(21), '₹21.00');
    });

    test('uses Indian grouping for thousands', () {
      expect(CurrencyFormatter.format(1250), '₹1,250.00');
      expect(CurrencyFormatter.format(48500), '₹48,500.00');
      expect(CurrencyFormatter.format(125000), '₹1,25,000.00');
    });

    test('preserves two decimal places', () {
      expect(CurrencyFormatter.format(12.5), '₹12.50');
      expect(CurrencyFormatter.format(12.99), '₹12.99');
    });

    test('handles negative amounts', () {
      expect(CurrencyFormatter.format(-1250), '-₹1,250.00');
    });
  });

  group('CurrencyFormatter USD override', () {
    test('formats with western grouping when currency is USD', () {
      expect(
        CurrencyFormatter.format(125000, currency: RestaurantCurrency.usd),
        '\$125,000.00',
      );
    });
  });
}
