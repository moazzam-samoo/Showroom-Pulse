import 'package:showroom_domain/showroom_domain.dart';

import 'cloud_subscription.dart';
import 'payment_proof.dart';

export 'package:showroom_domain/showroom_domain.dart' show BillingPeriod, PaymentKind, PaymentQuote;

/// A Cloud plan category as the app shows it (`plans/<id>`, written by the
/// License Manager's Plans tab): a price per period and what it includes.
class OfferPlan {
  const OfferPlan({
    required this.id,
    required this.name,
    required this.prices,
    this.rank = 0,
    this.phones = 1,
    this.branches = 1,
    this.staff = 0,
    this.prioritySupport = false,
  });
  final String id;
  final String name;

  /// The developer's order: a higher rank is a higher category.
  final int rank;
  final Map<BillingPeriod, int> prices;
  final int phones;
  final int branches;
  final int staff;
  final bool prioritySupport;

  /// The price of [period]; 0 when it is not sold.
  int priceOf(BillingPeriod period) => prices[period] ?? 0;

  /// The periods sold, shortest first.
  List<BillingPeriod> get periods => [
        for (final p in BillingPeriod.values)
          if (priceOf(p) > 0) p
      ];

  /// "3 owner phones", "2 branches", … for the cards.
  List<String> get features {
    String n(int v, String one, String many) => '$v ${v == 1 ? one : many}';
    return [
      n(phones, 'owner phone', 'owner phones'),
      n(branches, 'branch', 'branches'),
      n(staff, 'staff login', 'staff logins'),
      prioritySupport ? 'Priority support' : 'Normal support',
    ];
  }

  static OfferPlan? fromDoc(String id, Map<String, Object?> d) {
    final name = d['name'];
    if (d['active'] != true || name is! String || name.trim().isEmpty) return null;
    final prices = <BillingPeriod, int>{};
    final m = d['prices'];
    if (m is Map) {
      for (final p in BillingPeriod.values) {
        final v = m[p.name];
        if (v is int && v > 0) prices[p] = v;
      }
    } else {
      // A plan saved before categories: one length and one price.
      final period = switch (d['days']) {
        30 => BillingPeriod.monthly,
        180 => BillingPeriod.sixMonths,
        365 => BillingPeriod.yearly,
        _ => null
      };
      final price = d['pricePkr'];
      if (period != null && price is int && price > 0) prices[period] = price;
    }
    if (prices.isEmpty) return null;
    int i(String k, int fallback) => d[k] is int ? d[k] as int : fallback;
    return OfferPlan(
      id: id,
      name: name.trim(),
      rank: i('order', 0),
      prices: prices,
      phones: i('phones', 1),
      branches: i('branches', 1),
      staff: i('staff', 0),
      prioritySupport: d['support'] == 'priority',
    );
  }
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
    final rows = [
      for (final e in planDocs.entries) OfferPlan.fromDoc(e.key, e.value),
    ].whereType<OfferPlan>().toList()
      ..sort((a, b) => a.rank != b.rank ? a.rank.compareTo(b.rank) : a.name.compareTo(b.name));
    final trial = config?['trialDays'];
    final discount = config?['lifetimeDiscountPercent'];
    return CloudOffer(
      plans: rows,
      trialDays: trial is int && trial > 0 ? trial : 15,
      lifetimeDiscountPercent: discount is int && discount >= 0 && discount <= 100 ? discount : 20,
      accounts: PaymentAccounts.fromConfig(config),
    );
  }

  /// The periods some category sells: the Monthly | 6 Months | Yearly switch.
  List<BillingPeriod> get periods => [
        for (final p in BillingPeriod.values)
          if (plans.any((x) => x.priceOf(p) > 0)) p,
      ];

  /// The categories sold for [period].
  List<OfferPlan> plansFor(BillingPeriod period) => [
        for (final p in plans)
          if (p.priceOf(period) > 0) p
      ];

  OfferPlan? byId(String? id) => plans.where((p) => p.id == id).firstOrNull;

  /// The categories above [planId] (all of them when it is not offered).
  List<OfferPlan> higherThan(String? planId) {
    final current = byId(planId);
    return [
      for (final p in plans)
        if (current == null || p.rank > current.rank) p
    ];
  }

  /// [planId] is the highest category offered.
  bool isTop(String? planId) => byId(planId) != null && higherThan(planId).isEmpty;

  /// The same rule as the License Manager (`BillingConfig.priceFor`).
  int priceFor(OfferPlan p, BillingPeriod period, {required bool lifetime}) =>
      lifetime ? CloudBilling.withDiscount(p.priceOf(period), percent: lifetimeDiscountPercent) : p.priceOf(period);

  /// What paying for [plan] and [period] means for [sub] on [today]: the
  /// same rule the License Manager uses when it marks the payment.
  PaymentQuote quote(CloudSubscription? sub, OfferPlan plan, BillingPeriod period,
      {required DateTime today, required bool lifetime}) {
    final current = byId(sub?.planId);
    return CloudBilling.quote(
      today: DateTime.utc(today.year, today.month, today.day),
      paidUntil: sub?.paidUntil,
      paidFrom: sub?.paidFrom,
      pricePaidPkr: sub?.pricePaidPkr ?? 0,
      currentPeriod: sub?.period,
      samePlan: sub != null && plan.id == sub.planId,
      higher: current == null || plan.rank > current.rank,
      pricePkr: priceFor(plan, period, lifetime: lifetime),
      period: period,
    );
  }
}
// Authored by: Moazzam Samoo
