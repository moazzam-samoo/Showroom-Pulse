import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_subscription.dart';

/// Screen 5 (Cloud & Subscription) and the banner: what the owner is told
/// about the trial or plan, from `subscriptions/<ws>` (written by the
/// License Manager; same rules as its SubscriptionRepository.stateOf).
void main() {
  Map<String, Object?> doc({
    String trialEnds = '2026-12-21',
    String deleteAt = '2026-12-26',
    String paidUntil = '',
    String planName = '',
    bool pending = false,
    String deletedAt = '',
  }) =>
      {
        'showroom': 'Ali Motors',
        'trialStartedOn': '2026-12-06',
        'trialEndsAt': trialEnds,
        'deleteAt': deleteAt,
        'paidUntil': paidUntil,
        'planName': planName,
        'pricePaidPkr': 3000,
        'paymentPending': pending,
        'deletedAt': deletedAt,
        'lifetime': false,
      };

  CloudPlanStatus on(Map<String, Object?> d, DateTime day) => CloudSubscription.fromDoc(d).statusOn(day);

  test('the phones the plan paid for come with the subscription (kept in the offline copy); old ones: unknown', () {
    final s = CloudSubscription.fromDoc({...doc(paidUntil: '2027-12-06', planName: 'Yearly'), 'phones': 3});
    expect(s.phones, 3);
    expect(CloudSubscription.fromJson(s.toJson()).phones, 3);
    expect(CloudSubscription.fromDoc(doc()).phones, isNull);
  });

  test('trial: days left, an info banner', () {
    final s = on(doc(), DateTime(2026, 12, 6, 18, 30));
    expect((s.kind, s.daysLeft), (CloudPlanKind.trial, 15));
    expect(s.banner, 'Trial: 15 days left');
    expect(s.severity, BannerSeverity.info);
    expect(s.syncing, isTrue);
    expect(s.title, 'Free trial');
  });

  test('the last 3 days of the trial are a warning; 1 day is singular', () {
    final s = on(doc(), DateTime(2026, 12, 20));
    expect((s.kind, s.banner, s.severity), (CloudPlanKind.trialEnding, 'Trial: 1 day left', BannerSeverity.warning));
  });

  test('unpaid after the trial: sync stopped, delete in N days, the PC data is safe', () {
    final s = on(doc(), DateTime(2026, 12, 23));
    expect((s.kind, s.syncing, s.daysLeft), (CloudPlanKind.unpaid, false, 3));
    expect(s.banner,
        'Sync stopped. Pay within 3 days or the online copy is deleted. Your data on this PC is safe.');
    expect(s.severity, BannerSeverity.error);
  });

  test('a payment waiting for the check is never deleted', () {
    final s = on(doc(pending: true), DateTime(2026, 12, 30));
    expect(s.kind, CloudPlanKind.paymentPending);
    expect(s.banner, contains('being checked'));
  });

  test('paid: the plan and its end date; a renew reminder in the last 7 days', () {
    var s = on(doc(paidUntil: '2027-01-20', planName: 'Monthly'), DateTime(2026, 12, 25));
    expect((s.kind, s.title, s.banner), (CloudPlanKind.active, 'Monthly', null));
    expect(s.untilText, 'Paid until 20 Jan 2027');
    s = on(doc(paidUntil: '2027-01-20', planName: 'Monthly'), DateTime(2027, 1, 15));
    expect(s.banner, 'Your Cloud plan ends in 5 days. Renew to keep syncing.');
    expect(s.severity, BannerSeverity.warning);
    s = on(doc(paidUntil: '2027-01-20', planName: 'Monthly'), DateTime(2027, 1, 20));
    expect((s.kind, s.syncing), (CloudPlanKind.active, true), reason: 'the last paid day still syncs');
  });

  test('14 days of grace after the plan ends: still syncing, renew notice (plan §4.3)', () {
    var s = on(doc(paidUntil: '2027-01-20', planName: 'Monthly'), DateTime(2027, 1, 21));
    expect((s.kind, s.syncing, s.canPay), (CloudPlanKind.grace, true, true));
    expect(s.banner, 'Your Cloud plan ended on 20 Jan 2027. Sync continues for 14 more days. Renew to keep syncing.');
    expect(s.severity, BannerSeverity.warning);
    s = on(doc(paidUntil: '2027-01-20', planName: 'Monthly'), DateTime(2027, 2, 3));
    expect((s.kind, s.daysLeft), (CloudPlanKind.grace, 1));
    expect(s.banner, contains('1 more day.'));
  });

  test('expired plan (after the grace): sync stopped, renew', () {
    final s = on(doc(paidUntil: '2027-01-20', planName: 'Monthly'), DateTime(2027, 2, 4));
    expect((s.kind, s.syncing, s.severity), (CloudPlanKind.expired, false, BannerSeverity.error));
    expect(s.banner, contains('ended on 20 Jan 2027'));
    expect(s.banner, contains('safe'));
  });

  test('deleted online copy', () {
    final s = on(doc(deletedAt: '2026-12-27'), DateTime(2026, 12, 28));
    expect((s.kind, s.syncing), (CloudPlanKind.deleted, false));
    expect(s.banner, contains('deleted on 27 Dec 2026'));
  });

  test('a can pay/renew flag for every state but a waiting payment and a deleted copy', () {
    expect(on(doc(), DateTime(2026, 12, 6)).canPay, isTrue);
    expect(on(doc(pending: true), DateTime(2026, 12, 6)).canPay, isFalse);
    expect(on(doc(deletedAt: '2026-12-27'), DateTime(2026, 12, 28)).canPay, isFalse);
  });

  test('the document round-trips through prefs (offline shows the last one)', () {
    final s = CloudSubscription.fromDoc(doc(paidUntil: '2027-01-20', planName: 'Monthly'));
    final back = CloudSubscription.fromJson(s.toJson());
    expect(back.statusOn(DateTime(2027, 1, 1)).untilText, 'Paid until 20 Jan 2027');
  });
}
// Authored by: Moazzam Samoo
