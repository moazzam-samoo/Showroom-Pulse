import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/core/utils/price_formatter.dart';

void main() {
  group('PriceFormatter.formatPKR (lakh grouping)', () {
    final cases = {
      0.0: 'Rs. 0',
      999.0: 'Rs. 999',
      1000.0: 'Rs. 1,000',
      100000.0: 'Rs. 1,00,000',
      2500000.0: 'Rs. 25,00,000',
      123456789.0: 'Rs. 12,34,56,789',
      -150000.0: '-Rs. 1,50,000',
    };
    cases.forEach((input, expected) {
      test('$input -> $expected', () => expect(PriceFormatter.formatPKR(input), expected));
    });

    test('decimals are shown when asked', () {
      expect(PriceFormatter.formatPKR(1500.5, showDecimal: true), 'Rs. 1,500.50');
    });

    test('decimals never show 100 paisa', () {
      expect(PriceFormatter.formatPKR(1500.999, showDecimal: true), 'Rs. 1,501.00');
    });
  });

  group('PriceFormatter.formatLakhWords', () {
    final cases = {
      0.0: '0',
      950.0: '950',
      12500.0: '12K',
      100000.0: '1 LAC',
      720000.0: '7 LAC 20K',
      15000000.0: '1.50 Cr',
      10000000.0: '1 Cr',
      -720000.0: '-7 LAC 20K',
    };
    cases.forEach((input, expected) {
      test('$input -> $expected', () => expect(PriceFormatter.formatLakhWords(input), expected));
    });

    test('rounding up to a full lakh carries over (no "100K")', () {
      expect(PriceFormatter.formatLakhWords(199600), '2 LAC');
      expect(PriceFormatter.formatLakhWords(299999), '3 LAC');
    });
  });
}
