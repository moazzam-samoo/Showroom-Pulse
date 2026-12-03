import 'dart:convert';
import 'dart:math';

import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/data/models/sales_tax.dart';

typedef VerifiedTaxBase = ({int paisa, String reference});

class TaxQuote {
  const TaxQuote(this.mode, this.strn, this.netPaisa, this.lines);

  final TaxPriceMode? mode;
  final String strn;
  final int netPaisa;
  final List<SaleTaxLine> lines;

  int get taxPaisa => lines.fold(0, (sum, line) => sum + line.amountPaisa);
  int get grossPaisa => netPaisa + taxPaisa;
  bool get requiresRegistration =>
      strn.isEmpty && lines.any((line) => line.federal);

  void requireCollectionRegistration() {
    if (requiresRegistration) {
      throw const TaxValidationException(
          'Add the showroom STRN in Tax options to collect federal sales tax.');
    }
  }

  String get signature => jsonEncode([
        mode?.name,
        strn,
        netPaisa,
        lines.map((line) => line.toJson()).toList(),
      ]);
}

class TaxValidationException implements Exception {
  const TaxValidationException(this.message);
  final String message;
  @override
  String toString() => message;
}

class SalesTaxService {
  const SalesTaxService(this.isar);
  final Isar isar;

  static const maxPaisa = 99999999999999;
  static const _standardRuleKey = 'federal-template';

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

  static String money(int paisa) => 'Rs ${(paisa / 100).toStringAsFixed(2)}';

  Future<TaxConfig> config() async =>
      await isar.taxConfigs.get(1) ??
      (TaxConfig()
        ..mode = TaxPriceMode.addOn
        ..rules = [_standardRule()]);

  static TaxRule _standardRule() => TaxRule()
    ..key = _standardRuleKey
    ..name = 'Federal Sales Tax'
    ..enabled = true
    ..federal = true
    ..value = 1800;

  static void setEnabled(TaxConfig config, bool enabled) {
    config.enabled = enabled;
    if (!enabled) return;
    config.mode ??= TaxPriceMode.addOn;
    if (config.rules.any((rule) => rule.enabled)) return;
    final standardIndex =
        config.rules.indexWhere((rule) => rule.key == _standardRuleKey);
    if (standardIndex >= 0) {
      config.rules[standardIndex].enabled = true;
    } else {
      final preset = _standardRule();
      final names =
          config.rules.map((rule) => rule.name.trim().toLowerCase()).toSet();
      var suffix = 2;
      while (names.contains(preset.name.toLowerCase())) {
        preset.name = 'Federal Sales Tax (${suffix++})';
      }
      config.rules = [...config.rules, preset];
    }
  }

  static String registeredStrn(TaxConfig config) =>
      RegExp(r'^\d{13}$').hasMatch(config.strn) ? config.strn : '';

  Future<SaleTaxRecord?> receiptForSale(int saleId) => isar.saleTaxRecords
      .filter()
      .saleIdEqualTo(saleId)
      .cancelledAtIsNull()
      .findFirst();

  Future<void> save(TaxConfig config) => isar.writeTxn(() async {
        validate(config);
        final stored = await isar.taxConfigs.get(1);
        config.series = stored?.series ?? '';
        config.nextNumber = stored?.nextNumber ?? 1;
        await isar.taxConfigs.put(config);
      });

  static bool _overlap(TaxScope a, TaxScope b) =>
      a == b || a == TaxScope.all || b == TaxScope.all;

  static void validate(TaxConfig config) {
    final names = <String>{};
    final keys = <String>{};
    final federal = <TaxRule>[];
    for (final rule in config.rules) {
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
    if (config.enabled) {
      if (config.mode == null || !config.rules.any((rule) => rule.enabled)) {
        throw const TaxValidationException('Enable at least one tax rule.');
      }
    }
  }

  static List<TaxRule> applicable(TaxConfig config,
      {required bool used, required bool installment}) {
    if (!config.enabled) return [];
    return config.rules
        .where((rule) =>
            rule.enabled &&
            _overlap(rule.bikes, used ? TaxScope.second : TaxScope.first) &&
            _overlap(
                rule.sales, installment ? TaxScope.second : TaxScope.first))
        .toList();
  }

  static bool requiresBase(TaxRule rule,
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

  static TaxQuote quote(
    TaxConfig config, {
    required int enteredPaisa,
    required bool used,
    required bool installment,
    Map<String, VerifiedTaxBase> bases = const {},
  }) {
    final rules = applicable(config, used: used, installment: installment);
    if (rules.isEmpty) return TaxQuote(null, '', enteredPaisa, const []);
    if (enteredPaisa <= 0 || enteredPaisa > maxPaisa) {
      throw const TaxValidationException('Enter a positive sale price.');
    }
    final mode = config.mode ?? TaxPriceMode.addOn;
    final included = mode == TaxPriceMode.included;
    final strn = registeredStrn(config);
    final lines = <SaleTaxLine>[];
    final priceRates = <SaleTaxLine>[];
    for (final rule in rules) {
      final line = SaleTaxLine()
        ..ruleKey = rule.key
        ..name = rule.name
        ..federal = rule.federal
        ..fixed = rule.fixed
        ..rateOrAmount = rule.value;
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
    return TaxQuote(
        mode, lines.any((line) => line.federal) ? strn : '', net, lines);
  }

  static String newKey() {
    final random = Random.secure();
    return List.generate(
            12, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'))
        .join();
  }

  /// A restored database starts a fresh receipt series to avoid reissuing a
  /// number that belonged to sales made after the restored snapshot.
  static Future<void> rotateReceiptSeries(Isar isar) => isar.writeTxn(() async {
        final config = await isar.taxConfigs.get(1);
        if (config == null) return;
        config
          ..series = newKey()
          ..nextNumber = 1;
        await isar.taxConfigs.put(config);
      });
}

// Authored by: Moazzam Samoo
