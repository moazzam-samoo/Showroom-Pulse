import 'payment_proof.dart';

/// A Cloud plan as the Upgrade card shows it (`plans/<id>`, written by the
/// License Manager's Plans tab).
class OfferPlan {
  const OfferPlan({required this.id, required this.name, required this.days, required this.pricePkr, this.phones = 1});
  final String id;
  final String name;
  final int days;
  final int pricePkr;
  final int phones;
}

/// Where the plans and the billing settings come from (Firestore in the app).
abstract interface class PlanSource {
  /// Every `plans/<id>` document by id.
  Future<Map<String, Map<String, Object?>>> plans();

  /// `billing/config`, or null.
  Future<Map<String, Object?>?> config();
}

/// What Go Online costs (plan §4.6): the active plans in the developer's
/// order, the free trial length and the Lifetime discount.
class CloudOffer {
  const CloudOffer({
    required this.plans,
    this.trialDays = 15,
    this.lifetimeDiscountPercent = 20,
    this.accounts = const PaymentAccounts(),
  });

  final List<OfferPlan> plans;
  final int trialDays;

  /// Taken off every plan for a PC with a Lifetime (offline) license.
  final int lifetimeDiscountPercent;

  /// Where Pay / Renew (screen 3) tells the owner to send the money.
  final PaymentAccounts accounts;

  static Future<CloudOffer> load(PlanSource source) async {
    final (plans, config) = await (source.plans(), source.config()).wait;
    return from(plans, config);
  }

  static CloudOffer from(Map<String, Map<String, Object?>> planDocs, Map<String, Object?>? config) {
    final rows = <(int, OfferPlan)>[];
    for (final e in planDocs.entries) {
      final d = e.value;
      final name = d['name'];
      final days = d['days'];
      final price = d['pricePkr'];
      if (d['active'] != true || name is! String || name.trim().isEmpty || days is! int || days < 1) continue;
      if (price is! int || price < 0) continue;
      final phones = d['phones'];
      rows.add((
        d['order'] is int ? d['order'] as int : 0,
        OfferPlan(id: e.key, name: name.trim(), days: days, pricePkr: price, phones: phones is int ? phones : 1),
      ));
    }
    rows.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.name.compareTo(b.$2.name));
    final trial = config?['trialDays'];
    final discount = config?['lifetimeDiscountPercent'];
    return CloudOffer(
      plans: [for (final r in rows) r.$2],
      trialDays: trial is int && trial > 0 ? trial : 15,
      lifetimeDiscountPercent: discount is int && discount >= 0 && discount <= 100 ? discount : 20,
      accounts: PaymentAccounts.fromConfig(config),
    );
  }

  /// The same rule as the License Manager (`BillingConfig.priceFor`).
  int priceFor(OfferPlan p, {required bool lifetime}) =>
      lifetime ? (p.pricePkr * (100 - lifetimeDiscountPercent) / 100).round() : p.pricePkr;

  /// "1 month", "6 months", "1 year", or "45 days".
  static String lengthLabel(int days) {
    String n(int v, String unit) => '$v $unit${v == 1 ? '' : 's'}';
    if (days % 365 == 0) return n(days ~/ 365, 'year');
    if (days % 30 == 0) return n(days ~/ 30, 'month');
    return n(days, 'day');
  }
}
// Authored by: Moazzam Samoo
