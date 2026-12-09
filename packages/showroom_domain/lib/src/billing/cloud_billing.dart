/// How long a paid Cloud plan runs (owner decision 2026-12-06: every
/// category is sold Monthly, 6 Months or Yearly).
enum BillingPeriod {
  monthly(30, 'Monthly'),
  sixMonths(180, '6 Months'),
  yearly(365, 'Yearly');

  const BillingPeriod(this.days, this.label);
  final int days;
  final String label;

  static BillingPeriod? parse(Object? name) {
    for (final p in values) {
      if (p.name == name) return p;
    }
    return null;
  }
}

/// What a payment for a category and period would be on one showroom.
enum PaymentKind {
  /// No paid plan yet (trial): from today.
  firstPlan,

  /// The same category (any period), or any category after the last paid
  /// day: runs on from the last paid day if that has not passed.
  renew,

  /// A higher category while the plan runs: the unused part is credited
  /// and the new plan starts today.
  upgrade,

  /// A lower category while the plan runs: only at the renewal.
  lowerTooEarly;

  static PaymentKind? parse(Object? name) => values.where((k) => k.name == name).firstOrNull;
}

/// The price of a payment, the credit taken off, and what is due.
class PaymentQuote {
  const PaymentQuote({required this.kind, required this.pricePkr, this.creditPkr = 0, required this.until});
  final PaymentKind kind;

  /// The period's price (with any Lifetime discount).
  final int pricePkr;

  /// The unused part of the current plan (upgrades only).
  final int creditPkr;
  int get duePkr => CloudBilling.dueTodayPkr(newPricePkr: pricePkr, creditPkr: creditPkr);

  /// The last paid day after this payment.
  final DateTime until;
}

/// The money rules of Cloud plans, the same in the Windows app (what it
/// asks the owner to pay) and the License Manager (what it credits).
abstract final class CloudBilling {
  /// The unused part of what was paid for the plan running from [paidFrom]
  /// to [paidUntil] (its last paid day), on [today]; whole rupees, rounded
  /// down. An upgrade takes it off the new price.
  static int creditPkr({
    required int pricePaidPkr,
    required DateTime paidFrom,
    required DateTime paidUntil,
    required DateTime today,
  }) {
    final total = _days(paidFrom, paidUntil);
    if (total <= 0 || pricePaidPkr <= 0) return 0;
    final left = _days(today, paidUntil).clamp(0, total);
    return pricePaidPkr * left ~/ total;
  }

  /// What the owner pays today for an upgrade: never below zero.
  static int dueTodayPkr({required int newPricePkr, required int creditPkr}) =>
      newPricePkr - creditPkr < 0 ? 0 : newPricePkr - creditPkr;

  /// A price with the Lifetime discount ([percent] off), in whole rupees.
  static int withDiscount(int pricePkr, {required int percent}) => (pricePkr * (100 - percent) / 100).round();

  /// The unused part of a paid period worth [pricePaidPkr] on [today].
  /// [paidFrom] unknown (paid before categories): one [period] back.
  static int unusedPkr({
    required DateTime today,
    required DateTime? paidUntil,
    DateTime? paidFrom,
    required int pricePaidPkr,
    BillingPeriod? period,
  }) {
    if (paidUntil == null) return 0;
    final from = paidFrom ?? _addDays(paidUntil, -(period ?? BillingPeriod.monthly).days);
    return creditPkr(pricePaidPkr: pricePaidPkr, paidFrom: from, paidUntil: paidUntil, today: today);
  }

  /// What paying [pricePkr] for [period] of a category means on [today]
  /// for a showroom paid until [paidUntil] (null: never paid): [samePlan]
  /// renews, [higher] upgrades with the credit, a lower one waits.
  static PaymentQuote quote({
    required DateTime today,
    required DateTime? paidUntil,
    DateTime? paidFrom,
    required int pricePaidPkr,
    BillingPeriod? currentPeriod,
    required bool samePlan,
    required bool higher,
    required int pricePkr,
    required BillingPeriod period,
  }) {
    final fromToday = _addDays(today, period.days);
    if (paidUntil == null) return PaymentQuote(kind: PaymentKind.firstPlan, pricePkr: pricePkr, until: fromToday);
    if (_days(today, paidUntil) < 0) return PaymentQuote(kind: PaymentKind.renew, pricePkr: pricePkr, until: fromToday);
    if (samePlan) {
      return PaymentQuote(kind: PaymentKind.renew, pricePkr: pricePkr, until: _addDays(paidUntil, period.days));
    }
    if (!higher) return PaymentQuote(kind: PaymentKind.lowerTooEarly, pricePkr: pricePkr, until: paidUntil);
    return PaymentQuote(
      kind: PaymentKind.upgrade,
      pricePkr: pricePkr,
      creditPkr: unusedPkr(
          today: today, paidUntil: paidUntil, paidFrom: paidFrom, pricePaidPkr: pricePaidPkr, period: currentPeriod),
      until: fromToday,
    );
  }

  static DateTime _addDays(DateTime d, int n) => DateTime.utc(d.year, d.month, d.day + n);

  static int _days(DateTime a, DateTime b) =>
      DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
}
// Authored by: Moazzam Samoo
