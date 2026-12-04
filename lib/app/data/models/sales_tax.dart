import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/data/models/sync_key.dart';
import 'package:showroom_domain/showroom_domain.dart';

export 'package:showroom_domain/showroom_domain.dart' show TaxPriceMode, TaxScope;

part 'sales_tax.g.dart';

@embedded
class TaxRule implements TaxRuleSpec {
  @override
  String key = '';
  @override
  String name = '';
  @override
  bool enabled = false;
  @override
  bool federal = false;
  @override
  bool fixed = false;
  @override
  bool verified = false;
  @override
  int value = 0; // Paisa for fixed charges, basis points for percentages.
  @enumerated
  @override
  TaxScope bikes = TaxScope.all;
  @enumerated
  @override
  TaxScope sales = TaxScope.all;

  Map<String, dynamic> toJson() => {
        'key': key,
        'name': name,
        'enabled': enabled,
        'federal': federal,
        'fixed': fixed,
        'verified': verified,
        'value': value,
        'bikes': bikes.name,
        'sales': sales.name,
      };

  static TaxRule fromJson(Map<String, dynamic> json) => TaxRule()
    ..key = json['key'] as String
    ..name = json['name'] as String
    ..enabled = json['enabled'] as bool
    ..federal = json['federal'] as bool
    ..fixed = json['fixed'] as bool
    ..verified = json['verified'] as bool
    ..value = json['value'] as int
    ..bikes = TaxScope.values.byName(json['bikes'] as String)
    ..sales = TaxScope.values.byName(json['sales'] as String);
}

@collection
class TaxConfig with SyncKeyed implements TaxSetup {
  Id id = 1;
  @override
  bool enabled = false;
  @Enumerated(EnumType.name)
  @override
  TaxPriceMode? mode;
  @override
  String strn = '';
  String series = '';
  int nextNumber = 1;
  @override
  List<TaxRule> rules = [];

  Map<String, dynamic> toJson() => {
        ...syncKeyJson,
        'enabled': enabled,
        'mode': mode?.name,
        'strn': strn,
        'series': series,
        'nextNumber': nextNumber,
        'rules': rules.map((r) => r.toJson()).toList(),
      };

  static TaxConfig fromJson(Map<String, dynamic> json) => TaxConfig()
    ..readSyncKey(json)
    ..enabled = json['enabled'] as bool
    ..mode = json['mode'] == null
        ? null
        : TaxPriceMode.values.byName(json['mode'] as String)
    ..strn = json['strn'] as String
    ..series = json['series'] as String
    ..nextNumber = json['nextNumber'] as int
    ..rules = (json['rules'] as List)
        .cast<Map<String, dynamic>>()
        .map(TaxRule.fromJson)
        .toList();
}

@embedded
class SaleTaxLine {
  String ruleKey = '';
  String name = '';
  bool federal = false;
  bool fixed = false;
  int rateOrAmount = 0;
  int basePaisa = 0;
  int amountPaisa = 0;
  String? reference;

  Map<String, dynamic> toJson() => {
        'ruleKey': ruleKey,
        'name': name,
        'federal': federal,
        'fixed': fixed,
        'rateOrAmount': rateOrAmount,
        'basePaisa': basePaisa,
        'amountPaisa': amountPaisa,
        'reference': reference,
      };

  static SaleTaxLine fromJson(Map<String, dynamic> json) => SaleTaxLine()
    ..ruleKey = json['ruleKey'] as String
    ..name = json['name'] as String
    ..federal = json['federal'] as bool
    ..fixed = json['fixed'] as bool
    ..rateOrAmount = json['rateOrAmount'] as int
    ..basePaisa = json['basePaisa'] as int
    ..amountPaisa = json['amountPaisa'] as int
    ..reference = json['reference'] as String?;
}

@collection
class SaleTaxRecord with SyncKeyed {
  Id id = Isar.autoIncrement;
  @Index()
  late int saleId;

  /// The sale's sync uid, kept after the sale is undone: a local sale id
  /// can be given again to a later sale, the uid never is.
  String saleUid = '';
  @Index(unique: true)
  late String receiptNumber;
  DateTime issuedAt = DateTime.now();
  DateTime? cancelledAt;
  String? cancelledBy;
  String? cancellationReason;
  String strn = '';
  String bike = '';
  String customer = '';
  bool installment = false;
  @enumerated
  TaxPriceMode priceMode = TaxPriceMode.addOn;
  int netPaisa = 0;
  int grossPaisa = 0;
  int taxPaisa = 0;
  int upfrontPaisa = 0;
  int? originalMonthlyPaisa;
  int? originalMonths;
  List<SaleTaxLine> lines = [];

  Map<String, dynamic> toJson() => {
        ...syncKeyJson,
        'saleId': saleId,
        'saleUid': saleUid,
        'receiptNumber': receiptNumber,
        'issuedAt': issuedAt.toIso8601String(),
        'cancelledAt': cancelledAt?.toIso8601String(),
        'cancelledBy': cancelledBy,
        'cancellationReason': cancellationReason,
        'strn': strn,
        'bike': bike,
        'customer': customer,
        'installment': installment,
        'priceMode': priceMode.name,
        'netPaisa': netPaisa,
        'grossPaisa': grossPaisa,
        'taxPaisa': taxPaisa,
        'upfrontPaisa': upfrontPaisa,
        'originalMonthlyPaisa': originalMonthlyPaisa,
        'originalMonths': originalMonths,
        'lines': lines.map((l) => l.toJson()).toList(),
      };

  static SaleTaxRecord fromJson(Map<String, dynamic> json) => SaleTaxRecord()
    ..readSyncKey(json)
    ..saleId = json['saleId'] as int
    ..saleUid = json['saleUid'] as String? ?? ''
    ..receiptNumber = json['receiptNumber'] as String
    ..issuedAt = DateTime.parse(json['issuedAt'] as String)
    ..cancelledAt = DateTime.tryParse(json['cancelledAt'] as String? ?? '')
    ..cancelledBy = json['cancelledBy'] as String?
    ..cancellationReason = json['cancellationReason'] as String?
    ..strn = json['strn'] as String
    ..bike = json['bike'] as String
    ..customer = json['customer'] as String
    ..installment = json['installment'] as bool
    ..priceMode = TaxPriceMode.values.byName(json['priceMode'] as String)
    ..netPaisa = json['netPaisa'] as int
    ..grossPaisa = json['grossPaisa'] as int
    ..taxPaisa = json['taxPaisa'] as int
    ..upfrontPaisa = json['upfrontPaisa'] as int
    ..originalMonthlyPaisa = json['originalMonthlyPaisa'] as int?
    ..originalMonths = json['originalMonths'] as int?
    ..lines = (json['lines'] as List)
        .cast<Map<String, dynamic>>()
        .map(SaleTaxLine.fromJson)
        .toList();
}

@collection
class TaxRemittance with SyncKeyed {
  Id id = Isar.autoIncrement;
  DateTime date = DateTime.now();
  bool federal = true;
  int amountPaisa = 0;
  String reference = '';

  Map<String, dynamic> toJson() => {
        ...syncKeyJson,
        'date': date.toIso8601String(),
        'federal': federal,
        'amountPaisa': amountPaisa,
        'reference': reference,
      };

  static TaxRemittance fromJson(Map<String, dynamic> json) => TaxRemittance()
    ..readSyncKey(json)
    ..date = DateTime.parse(json['date'] as String)
    ..federal = json['federal'] as bool
    ..amountPaisa = json['amountPaisa'] as int
    ..reference = json['reference'] as String;
}

// Authored by: Moazzam Samoo
