import 'package:license_admin/auth_admin.dart';
import 'package:license_admin/firestore_rest.dart';
import 'package:license_admin/payment_proof_repository.dart';
import 'package:license_admin/plan_repository.dart';
import 'package:license_admin/subscription_repository.dart';
import 'package:license_admin/trial_request_repository.dart';
import 'package:test/test.dart';

/// Plan categories (owner decision 2026-12-06): Basic, Pro, Max, each sold
/// Monthly, 6 Months or Yearly; an upgrade credits the unused part of the
/// current plan and starts today; a lower category waits for the renewal.
void main() {
  late MemoryDocStore store;
  late PlanRepository plans;
  late SubscriptionRepository subs;
  late PaymentProofRepository proofs;
  late String basic, pro, max;
  var now = DateTime.utc(2026, 12, 5, 12);

  setUp(() async {
    now = DateTime.utc(2026, 12, 5, 12);
    store = MemoryDocStore();
    plans = PlanRepository(store, clock: () => now);
    subs = SubscriptionRepository(store, plans, clock: () => now, auth: MemoryAuthUsers());
    proofs = PaymentProofRepository(store, subs, clock: () => now);
    PlanInput cat(String name, int m, int six, int y, int phones, int branches, int staff, {bool priority = false}) =>
        PlanInput(
          name: name,
          prices: {BillingPeriod.monthly: m, BillingPeriod.sixMonths: six, BillingPeriod.yearly: y},
          phones: phones,
          branches: branches,
          staff: staff,
          prioritySupport: priority,
        );
    basic = (await plans.add(cat('Basic', 1500, 7500, 14000, 1, 1, 2))).id;
    pro = (await plans.add(cat('Pro', 3000, 15000, 28000, 3, 2, 5))).id;
    max = (await plans.add(cat('Max', 5000, 25000, 48000, 5, 3, 10, priority: true))).id;
  });

  Future<Subscription> trial({bool lifetime = false}) =>
      subs.startTrial(showroom: 'Ali Motors', email: 'ali@x.pk', pcId: 'PC-1', lifetime: lifetime);

  test('paying from the trial: the category and period, paid from today, with its features', () async {
    final s = await subs.markPaid((await trial()).id, pro, period: BillingPeriod.yearly);
    expect((s.planName, s.period, s.paidFrom, s.paidUntil), ('Pro', 'yearly', DateTime.utc(2026, 12, 5), DateTime.utc(2027, 12, 5)));
    expect((s.phones, s.branches, s.staff, s.prioritySupport, s.pricePaidPkr), (3, 2, 5, false, 28000));
    final doc = store.docs['subscriptions/${s.id}']!;
    expect((doc['period'], doc['paidFrom'], doc['branches'], doc['staff'], doc['support']),
        ('yearly', '2026-12-05', 2, 5, 'normal'));
  });

  test('a Lifetime license gets the discount on the period price', () async {
    final s = await subs.markPaid((await trial(lifetime: true)).id, max, period: BillingPeriod.yearly);
    expect((s.pricePaidPkr, s.prioritySupport), (38400, true));
  });

  test('without a period: the first one the category sells', () async {
    final s = await subs.markPaid((await trial()).id, basic);
    expect((s.period, s.paidUntil), ('monthly', DateTime.utc(2027, 1, 4)));
  });

  test('a period the category does not sell is refused', () async {
    final only = (await plans.add(const PlanInput(name: 'Yearly only', prices: {BillingPeriod.yearly: 9000}))).id;
    await expectLater(subs.markPaid((await trial()).id, only, period: BillingPeriod.monthly), throwsA(isA<ArgumentError>()));
  });

  group('renew', () {
    test('the same category before the end runs on from the last paid day', () async {
      final s = await subs.markPaid((await trial()).id, basic); // until 4 Jan
      now = DateTime.utc(2026, 12, 20, 12);
      final q = await subs.quote(s.id, basic, BillingPeriod.monthly);
      expect((q.kind, q.pricePkr, q.creditPkr, q.duePkr), (PaymentKind.renew, 1500, 0, 1500));
      final r = await subs.markPaid(s.id, basic);
      expect(r.paidUntil, DateTime.utc(2027, 2, 3));
    });

    test('after the end it starts today', () async {
      final s = await subs.markPaid((await trial()).id, basic);
      now = DateTime.utc(2027, 1, 10, 12);
      expect((await subs.markPaid(s.id, basic)).paidUntil, DateTime.utc(2027, 2, 9));
    });

    test('another period of the same category is a renew too (Monthly → Yearly)', () async {
      final s = await subs.markPaid((await trial()).id, basic);
      final r = await subs.markPaid(s.id, basic, period: BillingPeriod.yearly);
      expect((r.period, r.paidUntil), ('yearly', DateTime.utc(2028, 1, 4)));
    });
  });

  group('upgrade', () {
    test('mid-plan: the unused part is credited, the new plan starts today', () async {
      final s = await subs.markPaid((await trial()).id, basic); // Rs 1,500, 5 Dec → 4 Jan
      now = DateTime.utc(2026, 12, 20, 12); // 15 of 30 days left
      final q = await subs.quote(s.id, pro, BillingPeriod.yearly);
      expect((q.kind, q.pricePkr, q.creditPkr, q.duePkr), (PaymentKind.upgrade, 28000, 750, 27250));

      final u = await subs.markPaid(s.id, pro, period: BillingPeriod.yearly);
      expect((u.planName, u.paidFrom, u.paidUntil), ('Pro', DateTime.utc(2026, 12, 20), DateTime.utc(2027, 12, 20)));
      expect((u.pricePaidPkr, u.phones), (28000, 3), reason: 'worth the full price: Rs 27,250 paid + Rs 750 credit');
      final log = (await store.list('billing_log')).map((d) => '${d.data['detail']}').join('\n');
      expect(log, allOf(contains('upgrade'), contains('credit Rs 750')));
    });

    test('the amount sent counts with the credit (a proof for Rs 27,250)', () async {
      final s = await subs.markPaid((await trial()).id, basic);
      now = DateTime.utc(2026, 12, 20, 12);
      final u = await subs.markPaid(s.id, pro, period: BillingPeriod.yearly, amountPkr: 27250);
      expect(u.pricePaidPkr, 28000);
    });

    test('a credit larger than the new price: nothing to pay', () async {
      final s = await subs.markPaid((await trial()).id, pro, period: BillingPeriod.yearly); // Rs 28,000
      final q = await subs.quote(s.id, max, BillingPeriod.monthly);
      expect((q.kind, q.duePkr), (PaymentKind.upgrade, 0));
    });

    test('from the trial it is a plain new plan (no credit)', () async {
      final s = await trial();
      final q = await subs.quote(s.id, max, BillingPeriod.monthly);
      expect((q.kind, q.creditPkr, q.duePkr), (PaymentKind.firstPlan, 0, 5000));
    });
  });

  group('a lower category', () {
    test('while the plan runs: refused, it waits for the renewal', () async {
      final s = await subs.markPaid((await trial()).id, max);
      final q = await subs.quote(s.id, basic, BillingPeriod.monthly);
      expect(q.kind, PaymentKind.lowerTooEarly);
      await expectLater(
          subs.markPaid(s.id, basic),
          throwsA(isA<ArgumentError>()
              .having((e) => '${e.message}', 'message', allOf(contains('Basic'), contains('04 Jan 2027')))));
    });

    test('after the last paid day: allowed, from today', () async {
      final s = await subs.markPaid((await trial()).id, max);
      now = DateTime.utc(2027, 1, 5, 12);
      final r = await subs.markPaid(s.id, basic);
      expect((r.planName, r.paidUntil, r.phones), ('Basic', DateTime.utc(2027, 2, 4), 1));
    });
  });

  test('a payment proof carries its period: Accept credits that period', () async {
    final s = await trial();
    store.docs['payment_proofs/${s.id}'] = {
      'planId': pro,
      'planName': 'Pro',
      'period': 'sixMonths',
      'amountPkr': 15000,
      'method': 'bank',
      'tid': 'T1',
      'status': 'sent',
      'sentAt': now,
    };
    expect((await proofs.waiting()).single.period, BillingPeriod.sixMonths);
    final paid = await proofs.markPaid(s.id);
    expect((paid.period, paid.paidUntil), ('sixMonths', DateTime.utc(2027, 6, 3)));
  });

  test('a paid-first request carries its period', () async {
    final auth = MemoryAuthUsers()..add('u1', 'ali@x.pk');
    subs = SubscriptionRepository(store, plans, clock: () => now, auth: auth);
    final requests = TrialRequestRepository(store, subs, auth, clock: () => now);
    store.docs['trial_requests/u1'] = {
      'showroom': 'Ali Motors',
      'email': 'ali@x.pk',
      'pcId': 'PC-1',
      'branchId': 'b',
      'status': 'pending',
      'planId': max,
      'planName': 'Max',
      'period': 'yearly',
      'amountPkr': 48000,
      'method': 'bank',
      'tid': 'T1',
    };
    expect((await requests.pending()).single.period, BillingPeriod.yearly);
    final s = await requests.approve('u1');
    expect((s.planName, s.period, s.paidUntil, s.phones), ('Max', 'yearly', DateTime.utc(2027, 12, 5), 5));
  });
}
// Authored by: Moazzam Samoo
