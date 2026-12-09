import 'package:showroom_domain/showroom_domain.dart';
import 'package:test/test.dart';

/// Cloud plans (owner decision 2026-12-06): categories sold Monthly,
/// 6 Months or Yearly; an upgrade credits the unused part of the plan.
void main() {
  test('periods: days and names', () {
    expect([for (final p in BillingPeriod.values) (p.name, p.days, p.label)], [
      ('monthly', 30, 'Monthly'),
      ('sixMonths', 180, '6 Months'),
      ('yearly', 365, 'Yearly'),
    ]);
    expect(BillingPeriod.parse('sixMonths'), BillingPeriod.sixMonths);
    expect(BillingPeriod.parse('weekly'), isNull);
  });

  group('upgrade credit', () {
    final from = DateTime.utc(2026, 12, 1);
    final until = DateTime.utc(2027, 12, 1); // 365 days

    test('the unused part of what was paid, in whole rupees (rounded down)', () {
      // 100 of 365 days used: 265 left of Rs 14,400.
      final today = DateTime.utc(2027, 3, 11);
      expect(CloudBilling.creditPkr(pricePaidPkr: 14400, paidFrom: from, paidUntil: until, today: today),
          14400 * 265 ~/ 365);
    });

    test('nothing left after the last paid day; all of it on the first day', () {
      expect(CloudBilling.creditPkr(pricePaidPkr: 14400, paidFrom: from, paidUntil: until, today: DateTime.utc(2027, 12, 2)), 0);
      expect(CloudBilling.creditPkr(pricePaidPkr: 14400, paidFrom: from, paidUntil: until, today: from), 14400);
    });

    test('a wrong or empty period gives no credit', () {
      expect(CloudBilling.creditPkr(pricePaidPkr: 14400, paidFrom: until, paidUntil: from, today: from), 0);
      expect(CloudBilling.creditPkr(pricePaidPkr: 0, paidFrom: from, paidUntil: until, today: from), 0);
    });

    test('paid today: the new price less the credit, never below zero', () {
      expect(CloudBilling.dueTodayPkr(newPricePkr: 28000, creditPkr: 10000), 18000);
      expect(CloudBilling.dueTodayPkr(newPricePkr: 5000, creditPkr: 10000), 0);
    });
  });

  test('a price with the Lifetime discount, in whole rupees', () {
    expect(CloudBilling.withDiscount(18000, percent: 20), 14400);
    expect(CloudBilling.withDiscount(3333, percent: 20), 2666);
    expect(CloudBilling.withDiscount(3000, percent: 0), 3000);
  });

  group('quote', () {
    final today = DateTime.utc(2026, 12, 20);
    PaymentQuote q({DateTime? until, bool same = false, bool higher = true, BillingPeriod period = BillingPeriod.monthly}) =>
        CloudBilling.quote(
          today: today,
          paidFrom: until == null ? null : DateTime.utc(2026, 12, 5),
          paidUntil: until,
          pricePaidPkr: 1500,
          samePlan: same,
          higher: higher,
          pricePkr: 3000,
          period: period,
        );

    test('never paid: from today', () {
      final r = q();
      expect((r.kind, r.duePkr, r.until), (PaymentKind.firstPlan, 3000, DateTime.utc(2027, 1, 19)));
    });
    test('higher, running: credit, starts today', () {
      final r = q(until: DateTime.utc(2027, 1, 4));
      expect((r.kind, r.creditPkr, r.duePkr, r.until), (PaymentKind.upgrade, 750, 2250, DateTime.utc(2027, 1, 19)));
    });
    test('same, running: runs on from the last paid day', () {
      final r = q(until: DateTime.utc(2027, 1, 4), same: true, period: BillingPeriod.yearly);
      expect((r.kind, r.creditPkr, r.until), (PaymentKind.renew, 0, DateTime.utc(2028, 1, 4)));
    });
    test('lower, running: too early', () {
      expect(q(until: DateTime.utc(2027, 1, 4), higher: false).kind, PaymentKind.lowerTooEarly);
    });
    test('ended: a renew from today', () {
      final r = q(until: DateTime.utc(2026, 12, 19), higher: false);
      expect((r.kind, r.until), (PaymentKind.renew, DateTime.utc(2027, 1, 19)));
    });
    test('paidFrom unknown (before categories): counted back one period', () {
      final r = CloudBilling.quote(
          today: today,
          paidUntil: DateTime.utc(2027, 1, 4),
          pricePaidPkr: 1500,
          samePlan: false,
          higher: true,
          pricePkr: 3000,
          period: BillingPeriod.monthly);
      expect(r.creditPkr, 750);
    });
  });
}
// Authored by: Moazzam Samoo
