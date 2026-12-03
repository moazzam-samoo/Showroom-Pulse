import 'package:showroom_domain/showroom_domain.dart';
import 'package:test/test.dart';

const strn = '1234567890123';

TaxRuleData rule({
  String key = 'gst',
  String name = 'GST',
  bool federal = true,
  bool fixed = false,
  bool verified = false,
  int value = 1800,
  TaxScope bikes = TaxScope.all,
  TaxScope sales = TaxScope.all,
  bool enabled = true,
}) =>
    TaxRuleData(
      key: key,
      name: name,
      enabled: enabled,
      federal: federal,
      fixed: fixed,
      verified: verified,
      value: value,
      bikes: bikes,
      sales: sales,
    );

TaxSetupData setup(List<TaxRuleData> rules,
        {TaxPriceMode mode = TaxPriceMode.addOn,
        String strnValue = strn,
        bool enabled = true}) =>
    TaxSetupData(enabled: enabled, mode: mode, strn: strnValue, rules: rules);

void main() {
  group('quote', () {
    test('add-on 18% on Rs 100,000 adds Rs 18,000', () {
      final q = TaxCalculator.quote(setup([rule()]),
          enteredPaisa: 10000000, used: false, installment: false);
      expect(q.netPaisa, 10000000);
      expect(q.taxPaisa, 1800000);
      expect(q.grossPaisa, 11800000);
      expect(q.strn, strn);
      expect(q.lines.single.basePaisa, 10000000);
    });

    test('included 18% splits Rs 118,000 into 100,000 + 18,000', () {
      final q = TaxCalculator.quote(
          setup([rule()], mode: TaxPriceMode.included),
          enteredPaisa: 11800000,
          used: false,
          installment: false);
      expect((q.netPaisa, q.taxPaisa), (10000000, 1800000));
    });

    test('a fixed charge is added as is', () {
      final q = TaxCalculator.quote(
          setup([rule(key: 'fee', name: 'Fee', federal: false, fixed: true, value: 50000)]),
          enteredPaisa: 10000000,
          used: false,
          installment: false);
      expect(q.taxPaisa, 50000);
      expect(q.strn, '', reason: 'no federal line, no STRN on the receipt');
    });

    test('taxes off or no matching rule gives a tax-free quote', () {
      final off = TaxCalculator.quote(setup([rule()], enabled: false),
          enteredPaisa: 500, used: false, installment: false);
      expect((off.taxPaisa, off.mode), (0, null));
      final newOnly = TaxCalculator.quote(
          setup([rule(bikes: TaxScope.first)]),
          enteredPaisa: 500,
          used: true,
          installment: false);
      expect(newOnly.lines, isEmpty);
    });

    test('a registered used-bike sale needs a verified base', () {
      expect(
        () => TaxCalculator.quote(setup([rule()]),
            enteredPaisa: 10000000, used: true, installment: false),
        throwsA(isA<TaxValidationException>()),
      );
      final q = TaxCalculator.quote(setup([rule()]),
          enteredPaisa: 10000000,
          used: true,
          installment: false,
          bases: {'gst': (paisa: 2000000, reference: 'VAL-1')});
      expect(q.taxPaisa, 360000);
      expect(q.lines.single.reference, 'VAL-1');
    });

    test('rejects a zero price', () {
      expect(
        () => TaxCalculator.quote(setup([rule()]),
            enteredPaisa: 0, used: false, installment: false),
        throwsA(isA<TaxValidationException>()),
      );
    });
  });

  group('validate', () {
    test('overlapping active federal rules are refused', () {
      expect(
        () => TaxCalculator.validate(
            setup([rule(), rule(key: 'b', name: 'GST 2')])),
        throwsA(isA<TaxValidationException>()),
      );
    });

    test('duplicate names are refused', () {
      expect(
        () => TaxCalculator.validate(setup([
          rule(federal: false),
          rule(key: 'b', name: 'gst', federal: false),
        ])),
        throwsA(isA<TaxValidationException>()),
      );
    });

    test('a rate above 100% is refused', () {
      expect(() => TaxCalculator.validate(setup([rule(value: 10001)])),
          throwsA(isA<TaxValidationException>()));
    });
  });

  group('money', () {
    test('parsePaisa reads rupees with up to two decimals', () {
      expect(TaxCalculator.parsePaisa('1,234.5'), 123450);
      expect(TaxCalculator.parsePaisa('12.345'), isNull);
      expect(TaxCalculator.parsePaisa('-1'), isNull);
    });

    test('toPaisa refuses more than two decimals', () {
      expect(TaxCalculator.toPaisa(10.25), 1025);
      expect(() => TaxCalculator.toPaisa(10.255),
          throwsA(isA<TaxValidationException>()));
    });

    test('registeredStrn keeps only a 13-digit STRN', () {
      expect(TaxCalculator.registeredStrn(setup([], strnValue: strn)), strn);
      expect(TaxCalculator.registeredStrn(setup([], strnValue: '123')), '');
    });
  });
}
// Authored by: Moazzam Samoo
