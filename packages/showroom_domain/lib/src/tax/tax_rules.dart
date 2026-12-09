/// How a taxed price is entered. Stored by name; never rename.
enum TaxPriceMode { addOn, included }

/// Which bikes or sales a rule covers: `first` is new bikes / cash sales,
/// `second` is used bikes / installment sales. Stored; never reorder.
enum TaxScope { all, first, second }

/// One tax rule as the tax math reads it. The app's Isar `TaxRule`
/// implements this; other clients can use [TaxRuleData].
abstract interface class TaxRuleSpec {
  String get key;
  String get name;
  bool get enabled;
  bool get federal;
  bool get fixed;
  bool get verified;

  /// Paisa for a fixed charge, basis points for a rate.
  int get value;
  TaxScope get bikes;
  TaxScope get sales;
}

/// The tax settings as the tax math reads them. The app's Isar `TaxConfig`
/// implements this; other clients can use [TaxSetupData].
abstract interface class TaxSetup {
  bool get enabled;
  TaxPriceMode? get mode;
  String get strn;
  List<TaxRuleSpec> get rules;
}

class TaxRuleData implements TaxRuleSpec {
  const TaxRuleData({
    required this.key,
    required this.name,
    this.enabled = true,
    this.federal = false,
    this.fixed = false,
    this.verified = false,
    required this.value,
    this.bikes = TaxScope.all,
    this.sales = TaxScope.all,
  });

  @override
  final String key;
  @override
  final String name;
  @override
  final bool enabled;
  @override
  final bool federal;
  @override
  final bool fixed;
  @override
  final bool verified;
  @override
  final int value;
  @override
  final TaxScope bikes;
  @override
  final TaxScope sales;
}

class TaxSetupData implements TaxSetup {
  const TaxSetupData({
    this.enabled = true,
    this.mode = TaxPriceMode.addOn,
    this.strn = '',
    this.rules = const [],
  });

  @override
  final bool enabled;
  @override
  final TaxPriceMode? mode;
  @override
  final String strn;
  @override
  final List<TaxRuleSpec> rules;
}

/// One computed tax line of a sale.
class TaxLine {
  TaxLine({
    required this.ruleKey,
    required this.name,
    required this.federal,
    required this.fixed,
    required this.rateOrAmount,
    this.basePaisa = 0,
    this.amountPaisa = 0,
    this.reference,
  });

  final String ruleKey;
  final String name;
  final bool federal;
  final bool fixed;
  final int rateOrAmount;
  int basePaisa;
  int amountPaisa;
  String? reference;
}

/// A sale price split into net and tax, in paisa.
class TaxBreakdown {
  const TaxBreakdown(this.mode, this.strn, this.netPaisa, this.lines);

  /// Null when no tax applies.
  final TaxPriceMode? mode;

  /// The showroom STRN, printed only when a federal line is present.
  final String strn;
  final int netPaisa;
  final List<TaxLine> lines;

  int get taxPaisa => lines.fold(0, (sum, line) => sum + line.amountPaisa);
  int get grossPaisa => netPaisa + taxPaisa;
}

/// A verified taxable value entered for a rule (used and installment sales).
typedef VerifiedTaxBase = ({int paisa, String reference});

class TaxValidationException implements Exception {
  const TaxValidationException(this.message);
  final String message;
  @override
  String toString() => message;
}
// Authored by: Moazzam Samoo
