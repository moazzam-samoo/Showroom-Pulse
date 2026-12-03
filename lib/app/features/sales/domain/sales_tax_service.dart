import 'dart:convert';
import 'dart:math';

import 'package:isar_community/isar.dart';
import 'package:showroom_domain/showroom_domain.dart';
import 'package:tahir_showroom/app/data/models/sales_tax.dart';

export 'package:showroom_domain/showroom_domain.dart'
    show TaxValidationException, VerifiedTaxBase;

/// A tax quote with lines in the shape the receipt stores ([SaleTaxLine]).
/// The math is [TaxCalculator.quote] in the shared domain package.
class TaxQuote {
  const TaxQuote(this.mode, this.strn, this.netPaisa, this.lines);

  factory TaxQuote.from(TaxBreakdown breakdown) => TaxQuote(
        breakdown.mode,
        breakdown.strn,
        breakdown.netPaisa,
        breakdown.lines
            .map((line) => SaleTaxLine()
              ..ruleKey = line.ruleKey
              ..name = line.name
              ..federal = line.federal
              ..fixed = line.fixed
              ..rateOrAmount = line.rateOrAmount
              ..basePaisa = line.basePaisa
              ..amountPaisa = line.amountPaisa
              ..reference = line.reference)
            .toList(),
      );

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

class SalesTaxService {
  const SalesTaxService(this.isar);
  final Isar isar;

  static const maxPaisa = TaxCalculator.maxPaisa;
  static const _standardRuleKey = 'federal-template';

  static int? parsePaisa(String input) => TaxCalculator.parsePaisa(input);

  static int toPaisa(double amount) => TaxCalculator.toPaisa(amount);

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
      TaxCalculator.registeredStrn(config);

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

  static void validate(TaxConfig config) => TaxCalculator.validate(config);

  static List<TaxRule> applicable(TaxConfig config,
          {required bool used, required bool installment}) =>
      TaxCalculator.applicable(config, used: used, installment: installment)
          .cast<TaxRule>();

  static bool requiresBase(TaxRule rule,
          {required bool used,
          required bool installment,
          required bool registered}) =>
      TaxCalculator.requiresBase(rule,
          used: used, installment: installment, registered: registered);

  static TaxQuote quote(
    TaxConfig config, {
    required int enteredPaisa,
    required bool used,
    required bool installment,
    Map<String, VerifiedTaxBase> bases = const {},
  }) =>
      TaxQuote.from(TaxCalculator.quote(config,
          enteredPaisa: enteredPaisa,
          used: used,
          installment: installment,
          bases: bases));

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
