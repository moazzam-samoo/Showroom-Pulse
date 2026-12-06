import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/core/utils/sp_formatters.dart';

void main() {
  group('SpFormatters.formatPkr', () {
    test('formats integer paisa using South Asian lakh grouping', () {
      expect(SpFormatters.formatPkr(0), 'Rs 0');
      expect(SpFormatters.formatPkr(1500000), 'Rs 15,000');
      expect(SpFormatters.formatPkr(12800000), 'Rs 1,28,000');
      expect(SpFormatters.formatPkr(157300000), 'Rs 15,73,000');
      expect(SpFormatters.formatPkr(290000000), 'Rs 29,00,000');
    });

    test('formats non-zero paisa decimals and negative amounts', () {
      expect(SpFormatters.formatPkr(10050), 'Rs 100.50');
      expect(SpFormatters.formatPkr(10000, forceDecimals: true), 'Rs 100.00');
      expect(SpFormatters.formatPkr(-50000), '-Rs 500');
    });
  });

  group('SpFormatters.formatCompactLakhs', () {
    test('formats lakhs and thousands concisely', () {
      expect(SpFormatters.formatCompactLakhs(232300000), 'Rs 23.2L');
      expect(SpFormatters.formatCompactLakhs(157300000), 'Rs 15.7L');
      expect(SpFormatters.formatCompactLakhs(5000000), 'Rs 50k');
      expect(SpFormatters.formatCompactLakhs(85000), 'Rs 850');
    });
  });

  group('SpFormatters dates and masking', () {
    test('formats business dates and short timestamps', () {
      expect(
        SpFormatters.formatDate(DateTime(2026, 12, 10)),
        '10 Dec 2026',
      );
      expect(
        SpFormatters.formatShortDateTime(DateTime(2026, 12, 10, 16, 12)),
        '10 Dec, 4:12 pm',
      );
      expect(
        SpFormatters.formatMonthYear(DateTime(2026, 12, 10)),
        'Dec 2026',
      );
    });

    test('validates masked phone and CNIC strings', () {
      expect(SpFormatters.isMaskedIdentifier('0300-••••-4821'), isTrue);
      expect(SpFormatters.isMaskedIdentifier('41304-•••••••-1'), isTrue);
      expect(SpFormatters.isMaskedIdentifier('03001234821'), isFalse);
      expect(SpFormatters.isMaskedIdentifier('4130412345671'), isFalse);
    });
  });
}
// Authored by: Moazzam Samoo
