import 'tax_rules.dart';

/// Sales tax math in integer paisa. Rates are basis points (1800 = 18%).
class TaxCalculator {
  TaxCalculator._();

  static const maxPaisa = 99999999999999;

  static int? parsePaisa(String input) {
    final text = input.trim().replaceAll(',', '');
    if (!RegExp(r'^\d+(?:\.\d{0,2})?$').hasMatch(text)) return null;
    final tokens = text.split('.');
    final whole = int.tryParse(tokens.first);
    if (whole == null || whole > maxPaisa ~/ 100) return null;
    final cents =
        tokens.length == 1 ? 0 : int.parse(tokens.last.padRight(2, '0'));
    final paisa = whole * 100 + cents;
    return paisa <= maxPaisa ? paisa : null;
  }

  static int toPaisa(double amount) {
    if (!amount.isFinite || amount < 0 || amount > maxPaisa / 100) {
      throw const TaxValidationException('Enter a valid PKR amount.');
    }
    final scaled = amount * 100;
    if ((scaled - scaled.round()).abs() > 0.025) {
      throw const TaxValidationException('Use at most two decimal places.');
    }
    return scaled.round();
  }

  static String registeredStrn(TaxSetup setup) =>
      RegExp(r'^\d{13}$').hasMatch(setup.strn) ? setup.strn : '';

  static bool _overlap(TaxScope a, TaxScope b) =>
      a == b || a == TaxScope.all || b == TaxScope.all;

  static void validate(TaxSetup setup) {
    final names = <String>{};
    final keys = <String>{};
    final federal = <TaxRuleSpec>[];
    for (final rule in setup.rules) {
      if (rule.name.trim().isEmpty ||
          !names.add(rule.name.trim().toLowerCase()) ||
          rule.key.isEmpty ||
          !keys.add(rule.key)) {
        throw const TaxValidationException('Each tax must have a unique name.');
      }
      if (rule.value < 0 ||
          (rule.fixed
              ? rule.value == 0 || rule.value > maxPaisa
              : rule.value > 10000)) {
        throw const TaxValidationException(
            'Enter a positive fixed amount or a rate from 0 to 100%.');
      }
      if (rule.enabled && rule.federal) {
        if (federal.any((other) =>
            _overlap(rule.bikes, other.bikes) &&
            _overlap(rule.sales, other.sales))) {
          throw const TaxValidationException(
              'Active federal sales tax rules cannot overlap.');
        }
        federal.add(rule);
      }
    }
    if (setup.enabled) {
      if (setup.mode == null || !setup.rules.any((rule) => rule.enabled)) {
        throw const TaxValidationException('Enable at least one tax rule.');
      }
    }
  }

  static List<TaxRuleSpec> applicable(TaxSetup setup,
      {required bool used, required bool installment}) {
    if (!setup.enabled) return [];
    return setup.rules
        .where((rule) =>
            rule.enabled &&
            _overlap(rule.bikes, used ? TaxScope.second : TaxScope.first) &&
            _overlap(
                rule.sales, installment ? TaxScope.second : TaxScope.first))
        .toList();
  }

  static bool requiresBase(TaxRuleSpec rule,
          {required bool used,
          required bool installment,
          required bool registered}) =>
      !rule.fixed &&
      (rule.verified || (registered && rule.federal && (used || installment)));

  static int _roundedRatio(int value, int numerator, int denominator) {
    final divisor = BigInt.from(denominator);
    return ((BigInt.from(value) * BigInt.from(numerator) +
                divisor ~/ BigInt.two) ~/
            divisor)
        .toInt();
  }

  static TaxBreakdown quote(
    TaxSetup setup, {
    required int enteredPaisa,
    required bool used,
    required bool installment,
    Map<String, VerifiedTaxBase> bases = const {},
  }) {
    final rules = applicable(setup, used: used, installment: installment);
    if (rules.isEmpty) return TaxBreakdown(null, '', enteredPaisa, const []);
    if (enteredPaisa <= 0 || enteredPaisa > maxPaisa) {
      throw const TaxValidationException('Enter a positive sale price.');
    }
    final mode = setup.mode ?? TaxPriceMode.addOn;
    final included = mode == TaxPriceMode.included;
    final strn = registeredStrn(setup);
    final lines = <TaxLine>[];
    final priceRates = <TaxLine>[];
    for (final rule in rules) {
      final line = TaxLine(
        ruleKey: rule.key,
        name: rule.name,
        federal: rule.federal,
        fixed: rule.fixed,
        rateOrAmount: rule.value,
      );
      if (rule.fixed) {
        line.amountPaisa = rule.value;
      } else if (requiresBase(rule,
          used: used, installment: installment, registered: strn.isNotEmpty)) {
        final base = bases[rule.key];
        if (base == null ||
            base.paisa < 0 ||
            base.paisa > maxPaisa ||
            base.reference.trim().isEmpty) {
          throw TaxValidationException(
              'Enter the verified taxable value and reference for ${rule.name}.');
        }
        line
          ..basePaisa = base.paisa
          ..reference = base.reference.trim()
          ..amountPaisa = _roundedRatio(base.paisa, rule.value, 10000);
      } else {
        priceRates.add(line);
      }
      lines.add(line);
    }
    final independentTax =
        lines.fold<int>(0, (sum, line) => sum + line.amountPaisa);
    final rates =
        priceRates.fold<int>(0, (sum, line) => sum + line.rateOrAmount);
    final remainder = enteredPaisa - independentTax;
    if (included && remainder <= 0) {
      throw const TaxValidationException(
          'Included tax must be less than the entered price.');
    }
    for (final line in priceRates) {
      line.amountPaisa = included
          ? _roundedRatio(remainder, line.rateOrAmount, 10000 + rates)
          : _roundedRatio(enteredPaisa, line.rateOrAmount, 10000);
    }
    final tax = lines.fold<int>(0, (sum, line) => sum + line.amountPaisa);
    final net = included ? enteredPaisa - tax : enteredPaisa;
    if (net <= 0 || net + tax > maxPaisa) {
      throw const TaxValidationException(
          'The sale price and tax total are out of range.');
    }
    for (final line in priceRates) {
      line.basePaisa = net;
    }
    return TaxBreakdown(
        mode, lines.any((line) => line.federal) ? strn : '', net, lines);
  }
}
// Authored by: Moazzam Samoo
