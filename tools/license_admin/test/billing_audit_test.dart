import 'package:license_admin/auth_admin.dart';
import 'package:license_admin/firestore_rest.dart';
import 'package:license_admin/payment_proof_repository.dart';
import 'package:license_admin/plan_repository.dart';
import 'package:license_admin/subscription_repository.dart';
import 'package:license_admin/trial_request_repository.dart';
import 'package:test/test.dart';

/// Billing gaps found by the audit after commit 5713ce8 (2026-12-06).
void main() {
  late _Store store;
  late PlanRepository plans;
  late MemoryAuthUsers auth;
  late SubscriptionRepository subs;
  late PaymentProofRepository proofs;
  late TrialRequestRepository requests;
  late String monthly;
  var now = DateTime.utc(2026, 12, 5, 12);

  setUp(() async {
    now = DateTime.utc(2026, 12, 5, 12);
    store = _Store();
    plans = PlanRepository(store, clock: () => now);
    auth = MemoryAuthUsers();
    subs = SubscriptionRepository(store, plans, clock: () => now, auth: auth);
    proofs = PaymentProofRepository(store, subs, clock: () => now);
    requests = TrialRequestRepository(store, subs, auth, clock: () => now);
    monthly = (await plans.add(const PlanInput(name: 'Monthly', prices: {BillingPeriod.monthly: 3000}))).id;
  });

  /// An unpaid trial past its delete date, with synced data.
  Future<Subscription> dueTrial() async {
    auth.users['u1'] = const AuthUser(uid: 'u1', email: 'ali@x.pk', emailVerified: true);
    final s = await subs.startTrial(
        showroom: 'Ali Motors', email: 'ali@x.pk', pcId: 'PC-1', startedOn: DateTime.utc(2026, 11, 1), ownerUid: 'u1');
    await subs.giveClaims(s);
    store.docs['workspaces/${s.id}'] = {'changeSeq': 1};
    store.docs['workspaces/${s.id}/records/bike_0'] = {'seq': 1};
    return s;
  }

  void sendProof(String ws, {String planId = '', int amount = 3000}) => store.docs['payment_proofs/$ws'] = {
        'planId': planId.isEmpty ? monthly : planId,
        'planName': 'Monthly',
        'amountPkr': amount,
        'method': 'jazzCash',
        'tid': 'TX1',
        'status': 'sent',
        'sentAt': now,
        'image': 'AAAA',
      };

  group('critical: a payment waiting is never deleted', () {
    test('a receipt sent after the nightly scan read its list: the online copy is kept', () async {
      final s = await dueTrial();
      store.afterList['subscriptions'] = () async => sendProof(s.id);
      expect(await subs.cleanup(), isEmpty);
      expect(store.docs.containsKey('workspaces/${s.id}/records/bike_0'), isTrue);
      final after = Subscription.fromDoc(s.id, store.docs['subscriptions/${s.id}']!);
      expect((after.deletedAt, after.deleting, after.paymentPending), (null, false, true));
    });

    test('Delete now while a receipt waits (not yet marked pending): refused, nothing deleted', () async {
      final s = await dueTrial();
      sendProof(s.id);
      await expectLater(subs.deleteNow(s.id), throwsA(isA<ArgumentError>()));
      expect(store.docs.containsKey('workspaces/${s.id}/records/bike_0'), isTrue);
    });

    test('a receipt that lands after the delete was marked, before the records go: the delete is called off',
        () async {
      final s = await dueTrial();
      store.afterCommit = (paths) async {
        if (paths.contains('subscriptions/${s.id}') && store.docs['subscriptions/${s.id}']?['deleting'] == true) {
          store.afterCommit = null;
          sendProof(s.id);
        }
      };
      expect(await subs.cleanup(), isEmpty);
      expect(store.docs.containsKey('workspaces/${s.id}/records/bike_0'), isTrue);
      final after = Subscription.fromDoc(s.id, store.docs['subscriptions/${s.id}']!);
      expect((after.deletedAt, after.deleting, after.paymentPending), (null, false, true));
      expect(auth.claims['u1']?['ws'], s.id, reason: 'the owner keeps the workspace');
    });
  });

  test('one paid request approved twice at the same time makes one online showroom, paid once', () async {
    auth.add('u1', 'ali@x.pk');
    store.docs['trial_requests/u1'] = {
      'showroom': 'Ali Motors',
      'email': 'ali@x.pk',
      'pcId': 'PC-1',
      'branchId': 'b',
      'status': 'pending',
      'planId': monthly,
      'planName': 'Monthly',
      'amountPkr': 3000,
      'method': 'bank',
      'tid': 'T1',
    };
    await Future.wait([
      requests.approve('u1').then<Object>((s) => s, onError: (Object e) => e),
      requests.approve('u1').then<Object>((s) => s, onError: (Object e) => e),
    ]);
    final all = await subs.list();
    expect(all, hasLength(1));
    expect(all.single.paidUntil, DateTime.utc(2027, 1, 4), reason: '30 days once');
  });

  test('a late Reject cannot undo an accepted receipt', () async {
    final s = await subs.startTrial(showroom: 'Ali Motors', email: 'ali@x.pk', pcId: 'PC-1');
    sendProof(s.id);
    await proofs.markPaid(s.id);
    await expectLater(proofs.reject(s.id, 'wrong TID'), throwsA(isA<ArgumentError>()));
    expect(store.docs['payment_proofs/${s.id}']!['status'], 'paid');
  });

  group('manual Mark paid credits one period', () {
    test('the billing log fails: the payment and its log are saved together or not at all', () async {
      final s = await subs.startTrial(showroom: 'Ali Motors', email: 'ali@x.pk', pcId: 'PC-1');
      store.failLogAdds = true;
      final paid = await subs.markPaid(s.id, monthly, paymentId: 'pay-1');
      expect(paid.paidUntil, DateTime.utc(2027, 1, 4));
      expect(store.docs.keys.where((k) => k.startsWith('billing_log/')), isNotEmpty);
    });

    test('pressed again (a lost reply): the same payment is not credited twice', () async {
      final s = await subs.startTrial(showroom: 'Ali Motors', email: 'ali@x.pk', pcId: 'PC-1');
      await subs.markPaid(s.id, monthly, paymentId: 'pay-1');
      final again = await subs.markPaid(s.id, monthly, paymentId: 'pay-1');
      expect(again.paidUntil, DateTime.utc(2027, 1, 4), reason: '30 days, not 60');
    });
  });

  test('the plan edited after the owner paid: the owner gets what they paid for', () async {
    final family =
        (await plans.add(const PlanInput(name: 'Family', prices: {BillingPeriod.sixMonths: 8000}, phones: 3))).id;
    final s = await subs.startTrial(showroom: 'Ali Motors', email: 'ali@x.pk', pcId: 'PC-1');
    sendProof(s.id, planId: family, amount: 8000);
    now = now.add(const Duration(hours: 1));
    await plans.update(family, const PlanInput(name: 'Family', prices: {BillingPeriod.sixMonths: 9000}, phones: 1));
    final paid = await proofs.markPaid(s.id);
    expect((paid.paidUntil, paid.phones), (DateTime.utc(2027, 6, 3), 3), reason: '180 days and 3 phones, as sent');
  });

  test('sync stops at midnight in Pakistan, not 05:00', () async {
    final s = await subs.startTrial(showroom: 'Ali Motors', email: 'ali@x.pk', pcId: 'PC-1'); // ends 20 Dec
    expect(store.docs['subscriptions/${s.id}']!['syncUntil'], DateTime.utc(2026, 12, 19, 19),
        reason: '20 Dec 00:00 in Pakistan');
  });

  test('the receipt picture of a paid-first request is removed 30 days after the decision', () async {
    auth.add('u1', 'ali@x.pk');
    store.docs['trial_requests/u1'] = {
      'showroom': 'Ali Motors',
      'email': 'ali@x.pk',
      'pcId': 'PC-1',
      'branchId': 'b',
      'status': 'pending',
      'planId': monthly,
      'planName': 'Monthly',
      'amountPkr': 3000,
      'method': 'bank',
      'tid': 'T1',
      'image': 'AAAA',
    };
    await requests.approve('u1');
    now = now.add(const Duration(days: 29));
    await proofs.beforeCleanup();
    expect(store.docs['trial_requests/u1']!.containsKey('image'), isTrue);
    now = now.add(const Duration(days: 1));
    await proofs.beforeCleanup();
    expect(store.docs['trial_requests/u1']!.containsKey('image'), isFalse);
    expect(store.docs['trial_requests/u1']!['tid'], 'T1', reason: 'the TID stays');
  });

  test('after the online copy is deleted, Mark paid says to go online again (a new workspace)', () async {
    final s = await dueTrial();
    await subs.cleanup();
    await expectLater(
        subs.markPaid(s.id, monthly), throwsA(isA<ArgumentError>().having((e) => '${e.message}', 'message', contains('Go Online again'))));
  });

  test('the delete closes the request of the owner, so the PC can show it and Go Online again', () async {
    final s = await dueTrial();
    store.docs['trial_requests/u1'] = {'status': 'approved', 'workspace': s.id, 'email': 'ali@x.pk', 'tid': ''};
    now = DateTime.utc(2026, 12, 5, 12);
    await subs.cleanup();
    final r = store.docs['trial_requests/u1']!;
    expect((r['status'], r['workspace'], r['deletedOn']), ('closed', s.id, '2026-12-05'));
  });

  test('a subscription keeps the phones of the plan paid for (a renamed or hidden plan changes nothing)', () async {
    final family = (await plans.add(const PlanInput(name: 'Family', prices: {BillingPeriod.monthly: 5000}, phones: 3))).id;
    final s = await subs.startTrial(showroom: 'Ali Motors', email: 'ali@x.pk', pcId: 'PC-1');
    expect(store.docs['subscriptions/${s.id}']!['phones'], 1, reason: 'the trial');
    await subs.markPaid(s.id, family);
    await plans.update(family, const PlanInput(name: 'Family plus', prices: {BillingPeriod.monthly: 5000}, phones: 3));
    await plans.setActive(family, false);
    expect(store.docs['subscriptions/${s.id}']!['phones'], 3);
  });
}

/// Hooks for a second process acting in the middle, and a failing log.
class _Store extends MemoryDocStore {
  final afterList = <String, Future<void> Function()>{};
  Future<void> Function(List<String> paths)? afterCommit;
  bool failLogAdds = false;

  @override
  Future<List<StoredDoc>> list(String collectionPath) async {
    final result = await super.list(collectionPath);
    final hook = afterList.remove(collectionPath);
    if (hook != null) await hook();
    return result;
  }

  @override
  Future<bool> commit(List<DocWrite> writes) async {
    final ok = await super.commit(writes);
    final hook = afterCommit;
    if (ok && hook != null) await hook([for (final w in writes) w.path]);
    return ok;
  }

  @override
  Future<String> add(String collectionPath, Map<String, Object?> data) {
    if (failLogAdds && collectionPath == 'billing_log') throw StateError('log write failed');
    return super.add(collectionPath, data);
  }
}
// Authored by: Moazzam Samoo
