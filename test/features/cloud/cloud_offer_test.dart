import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_domain/showroom_domain.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_offer.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_subscription.dart';
import 'package:tahir_showroom/app/features/cloud/domain/payment_proof.dart';

/// Cloud plan categories (Basic, Pro, Max), each sold Monthly, 6 Months or
/// Yearly, as the License Manager's Plans tab stores them (owner decision
/// 2026-12-06), and what a payment means for a running plan.
void main() {
  Map<String, Object?> cat(String name, int order, int m, int six, int y,
          {int phones = 1, int branches = 1, int staff = 2, bool priority = false, bool active = true}) =>
      {
        'name': name,
        'order': order,
        'prices': {'monthly': m, 'sixMonths': six, 'yearly': y},
        'phones': phones,
        'branches': branches,
        'staff': staff,
        'support': priority ? 'priority' : 'normal',
        'active': active,
      };

  final offer = CloudOffer.from({
    'max': cat('Max', 3, 5000, 25000, 48000, phones: 5, branches: 3, staff: 10, priority: true),
    'basic': cat('Basic', 1, 1500, 7500, 14000),
    'pro': cat('Pro', 2, 3000, 15000, 28000, phones: 3, branches: 2, staff: 5),
    'old': cat('Old', 0, 100, 0, 0, active: false),
  }, {
    'trialDays': 15,
    'lifetimeDiscountPercent': 20
  });

  OfferPlan plan(String id) => offer.plans.singleWhere((p) => p.id == id);

  test('only active categories, lowest first, with their prices and features', () {
    expect(offer.plans.map((p) => p.name), ['Basic', 'Pro', 'Max']);
    final pro = plan('pro');
    expect(
        (pro.priceOf(BillingPeriod.monthly), pro.priceOf(BillingPeriod.sixMonths), pro.priceOf(BillingPeriod.yearly)),
        (3000, 15000, 28000));
    expect((pro.phones, pro.branches, pro.staff, pro.prioritySupport), (3, 2, 5, false));
    expect(plan('max').prioritySupport, isTrue);
    expect(offer.periods, BillingPeriod.values);
  });

  test('a period sold by no category is not in the switch; a category without it is not shown for it', () {
    final o = CloudOffer.from({
      'a': cat('Basic', 1, 1500, 0, 14000),
      'b': cat('Pro', 2, 3000, 0, 0),
    }, null);
    expect(o.periods, [BillingPeriod.monthly, BillingPeriod.yearly]);
    expect(o.plansFor(BillingPeriod.yearly).map((p) => p.name), ['Basic']);
  });

  test('a plan saved before categories (days + pricePkr) is read as one period', () {
    final o = CloudOffer.from({
      'm': {'name': 'Monthly', 'days': 30, 'pricePkr': 3000, 'active': true},
      'bad': {'name': 'No price', 'days': 30, 'active': true},
    }, null);
    expect(o.plans.single.periods, [BillingPeriod.monthly]);
    expect(o.plans.single.priceOf(BillingPeriod.monthly), 3000);
  });

  test('a Lifetime PC pays the discounted price, as the License Manager counts it', () {
    expect(offer.priceFor(plan('pro'), BillingPeriod.yearly, lifetime: false), 28000);
    expect(offer.priceFor(plan('pro'), BillingPeriod.yearly, lifetime: true), 22400);
  });

  test('without billing/config the defaults apply (15 days, 20%)', () {
    final o = CloudOffer.from({'p1': cat('Basic', 1, 1500, 0, 0)}, null);
    expect((o.trialDays, o.lifetimeDiscountPercent), (15, 20));
  });

  test('higher categories and the top one', () {
    expect(offer.higherThan('basic').map((p) => p.name), ['Pro', 'Max']);
    expect(offer.higherThan('max'), isEmpty);
    expect((offer.isTop('max'), offer.isTop('pro')), (true, false));
    expect(offer.higherThan('gone').map((p) => p.name), ['Basic', 'Pro', 'Max'],
        reason: 'an unknown plan is the lowest');
  });

  group('quote', () {
    CloudSubscription paid(String planId, String from, String until, int price) => CloudSubscription.fromDoc({
          'trialEndsAt': '2026-11-20',
          'deleteAt': '2026-11-25',
          'paidFrom': from,
          'paidUntil': until,
          'planId': planId,
          'planName': planId,
          'period': 'monthly',
          'pricePaidPkr': price,
        });
    final today = DateTime(2026, 12, 20);

    test('no paid plan yet: the full price from today', () {
      final trial = CloudSubscription.fromDoc({'trialEndsAt': '2026-12-21', 'deleteAt': '2026-12-26'});
      final q = offer.quote(trial, plan('pro'), BillingPeriod.monthly, today: today, lifetime: false);
      expect((q.kind, q.duePkr, q.creditPkr), (PaymentKind.firstPlan, 3000, 0));
    });

    test('a higher category mid-plan: the unused part is the credit', () {
      final s = paid('basic', '2026-12-05', '2027-01-04', 1500); // 15 of 30 days left
      final q = offer.quote(s, plan('pro'), BillingPeriod.yearly, today: today, lifetime: false);
      expect((q.kind, q.pricePkr, q.creditPkr, q.duePkr), (PaymentKind.upgrade, 28000, 750, 27250));
    });

    test('the same category: a renew at the full price', () {
      final s = paid('pro', '2026-12-05', '2027-01-04', 3000);
      final q = offer.quote(s, plan('pro'), BillingPeriod.monthly, today: today, lifetime: false);
      expect((q.kind, q.duePkr), (PaymentKind.renew, 3000));
    });

    test('a lower category while the plan runs: only at the renewal', () {
      final s = paid('max', '2026-12-05', '2027-01-04', 5000);
      expect(offer.quote(s, plan('basic'), BillingPeriod.monthly, today: today, lifetime: false).kind,
          PaymentKind.lowerTooEarly);
    });

    test('after the last paid day any category is a renew from today', () {
      final s = paid('max', '2026-11-05', '2026-12-05', 5000);
      final q = offer.quote(s, plan('basic'), BillingPeriod.monthly, today: today, lifetime: false);
      expect((q.kind, q.duePkr), (PaymentKind.renew, 1500));
    });
  });

  test('the subscription keeps the category, period, start and features (also in the offline cache)', () {
    final s = CloudSubscription.fromDoc({
      'trialEndsAt': '2026-11-20',
      'deleteAt': '2026-11-25',
      'paidFrom': '2026-12-05',
      'paidUntil': '2027-12-05',
      'planId': 'pro',
      'planName': 'Pro',
      'period': 'yearly',
      'pricePaidPkr': 28000,
      'phones': 3,
      'branches': 2,
      'staff': 5,
      'support': 'normal',
    });
    final back = CloudSubscription.fromJson(s.toJson());
    for (final x in [s, back]) {
      expect((x.planId, x.period, x.paidFrom, x.pricePaidPkr),
          ('pro', BillingPeriod.yearly, DateTime.utc(2026, 12, 5), 28000));
      expect((x.phones, x.branches, x.staff, x.prioritySupport), (3, 2, 5, false));
    }
    expect(s.planLabel, 'Pro · Yearly');
  });

  test('a payment proof says its period, and an upgrade its credit', () {
    final f = PaymentProof(
      planId: 'pro',
      planName: 'Pro',
      period: BillingPeriod.yearly,
      kind: PaymentKind.upgrade,
      creditPkr: 750,
      amountPkr: 27250,
      method: PayMethod.bank,
      tid: 'T1',
    ).toFields();
    expect((f['period'], f['kind'], f['creditPkr'], f['amountPkr']), ('yearly', 'upgrade', 750, 27250));
  });
}
// Authored by: Moazzam Samoo
