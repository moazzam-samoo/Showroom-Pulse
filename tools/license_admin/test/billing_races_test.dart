import 'package:license_admin/auth_admin.dart';
import 'package:license_admin/firestore_rest.dart';
import 'package:license_admin/payment_proof_repository.dart';
import 'package:license_admin/plan_repository.dart';
import 'package:license_admin/subscription_repository.dart';
import 'package:test/test.dart';

/// Billing actions that can run at the same time (the License Manager on
/// the developer's PC and the nightly cleanup on GitHub), and retries after
/// a lost reply. Found by the audit of 2026-12-06.
void main() {
  late _HookStore store;
  late PlanRepository plans;
  late MemoryAuthUsers auth;
  late SubscriptionRepository subs;
  late PaymentProofRepository proofs;
  late String monthly;
  var now = DateTime.utc(2026, 12, 5, 12);

  setUp(() async {
    now = DateTime.utc(2026, 12, 5, 12);
    store = _HookStore();
    plans = PlanRepository(store, clock: () => now);
    auth = MemoryAuthUsers();
    subs = SubscriptionRepository(store, plans, clock: () => now, auth: auth);
    proofs = PaymentProofRepository(store, subs, clock: () => now);
    monthly = (await plans.add(const PlanInput(name: 'Monthly', prices: {BillingPeriod.monthly: 3000}))).id;
  });

  /// An unpaid trial past its delete date (ended 16 Nov, delete 21 Nov),
  /// with synced data and the owner's claims.
  Future<Subscription> dueTrial({String pc = 'PC-1', String email = 'ali@x.pk', String owner = 'u1'}) async {
    auth.users[owner] = AuthUser(uid: owner, email: email, emailVerified: true);
    final s = await subs.startTrial(
        showroom: 'Ali Motors', email: email, pcId: pc, startedOn: DateTime.utc(2026, 11, 1), ownerUid: owner);
    await subs.giveClaims(s);
    store.docs['workspaces/${s.id}'] = {'changeSeq': 3};
    for (var i = 0; i < 3; i++) {
      store.docs['workspaces/${s.id}/records/bike_$i'] = {'seq': i + 1};
    }
    return s;
  }

  void sendProof(String ws, {String tid = 'TX1'}) => store.docs['payment_proofs/$ws'] = {
        'planId': monthly,
        'planName': 'Monthly',
        'amountPkr': 3000,
        'method': 'jazzCash',
        'tid': tid,
        'status': 'sent',
        'sentAt': now,
      };

  group('payment and the nightly delete at the same time (critical)', () {
    test('paid after the cleanup read its list: the online copy is kept and the plan stays active', () async {
      final s = await dueTrial();
      store.afterList['subscriptions'] = () => subs.markPaid(s.id, monthly);

      final done = await subs.cleanup();

      expect(done, isEmpty);
      final after = Subscription.fromDoc(s.id, store.docs['subscriptions/${s.id}']!);
      expect((subs.stateOf(after), after.deletedAt), (SubscriptionState.active, null));
      expect(store.docs.keys.where((k) => k.startsWith('workspaces/${s.id}')), hasLength(4));
      expect(auth.claims['u1']?['ws'], s.id, reason: 'the owner can still sync');
    });

    test('a receipt accepted after the cleanup read its list: the same, kept and active', () async {
      final s = await dueTrial();
      sendProof(s.id);
      store.afterList['subscriptions'] = () => proofs.markPaid(s.id);

      expect(await subs.cleanup(), isEmpty);
      final after = Subscription.fromDoc(s.id, store.docs['subscriptions/${s.id}']!);
      expect(subs.stateOf(after), SubscriptionState.active);
      expect(store.docs['payment_proofs/${s.id}']!['status'], 'paid');
      expect(store.docs.containsKey('workspaces/${s.id}/records/bike_0'), isTrue);
    });

    test('payment while the delete is under way is refused with a plain message; after it too (Go Online again)',
        () async {
      final s = await dueTrial();
      Object? refused;
      store.beforeDelete['workspaces/${s.id}/records/bike_1'] = () async {
        try {
          await subs.markPaid(s.id, monthly);
        } catch (e) {
          refused = e;
        }
      };
      expect(await subs.cleanup(), hasLength(1));
      expect(refused, isA<ArgumentError>());
      expect('$refused', contains('being deleted'));

      // Plan §4.6: paying after the delete makes a new workspace, from the PC.
      await expectLater(subs.markPaid(s.id, monthly), throwsA(isA<ArgumentError>()));
      expect(auth.claims['u1'], isEmpty);
    });

    test('a delete cut off half way is finished by the next cleanup', () async {
      final s = await dueTrial();
      store.beforeDelete['workspaces/${s.id}/records/bike_1'] = () async => throw StateError('connection closed');
      await expectLater(subs.cleanup(), throwsA(isA<StateError>()));
      store.beforeDelete.clear();

      expect(await subs.cleanup(), hasLength(1));
      expect(store.docs.keys.where((k) => k.startsWith('workspaces/${s.id}')), isEmpty);
      final after = Subscription.fromDoc(s.id, store.docs['subscriptions/${s.id}']!);
      expect((subs.stateOf(after), after.deletedDocs), (SubscriptionState.deleted, 4));
    });
  });

  group('one receipt credits one period (retry-safe)', () {
    test('the reply of Accept was lost: pressing it again does not add a second month', () async {
      final s = await subs.startTrial(showroom: 'Ali Motors', email: 'ali@x.pk', pcId: 'PC-1');
      sendProof(s.id);
      store.loseNextCommitReply = true;
      await expectLater(proofs.markPaid(s.id), throwsA(isA<StateError>()));

      final again = await proofs.markPaid(s.id);
      expect(again.paidUntil, DateTime.utc(2027, 1, 4), reason: '30 days once, not 60');
      expect(store.docs['payment_proofs/${s.id}']!['status'], 'paid');
    });

    test('saving fails before anything is written: nothing is credited, Accept works later', () async {
      final s = await subs.startTrial(showroom: 'Ali Motors', email: 'ali@x.pk', pcId: 'PC-1');
      sendProof(s.id);
      store.failNextCommit = true;
      await expectLater(proofs.markPaid(s.id), throwsA(isA<StateError>()));
      expect(Subscription.fromDoc(s.id, store.docs['subscriptions/${s.id}']!).paidUntil, isNull);
      expect(store.docs['payment_proofs/${s.id}']!['status'], 'sent');

      expect((await proofs.markPaid(s.id)).paidUntil, DateTime.utc(2027, 1, 4));
    });
  });

  group('one free trial per PC and per email', () {
    test('two Approves at the same time for the same PC: only one trial starts', () async {
      final results = await Future.wait([
        subs.startTrial(showroom: 'A', email: 'a@x.pk', pcId: 'PC-1').then<Object>((s) => s, onError: (Object e) => e),
        subs.startTrial(showroom: 'B', email: 'b@x.pk', pcId: 'PC-1').then<Object>((s) => s, onError: (Object e) => e),
      ]);
      expect(results.whereType<Subscription>(), hasLength(1));
      expect(results.whereType<ArgumentError>().single.message, contains('PC already had a free trial'));
      expect(await subs.list(), hasLength(1));
    });

    test('two at the same time for the same email on two PCs: only one', () async {
      final results = await Future.wait([
        subs.startTrial(showroom: 'A', email: 'a@x.pk', pcId: 'PC-1').then<Object>((s) => s, onError: (Object e) => e),
        subs.startTrial(showroom: 'A', email: 'a@x.pk', pcId: 'PC-2').then<Object>((s) => s, onError: (Object e) => e),
      ]);
      expect(results.whereType<Subscription>(), hasLength(1));
      expect(await subs.list(), hasLength(1));
    });
  });

  group('14 days of grace after a paid plan ends (plan §4.3)', () {
    test('sync keeps working for 14 days with a renew notice, then stops', () async {
      final s = await subs.startTrial(showroom: 'Ali Motors', email: 'ali@x.pk', pcId: 'PC-1');
      final paid = await subs.markPaid(s.id, monthly); // until 4 Jan 2027
      expect(store.docs['subscriptions/${s.id}']!['syncUntil'], DateTime.utc(2027, 1, 18, 19), reason: '19 Jan 00:00 PKT');

      now = DateTime.utc(2027, 1, 5, 12);
      expect(subs.stateOf(paid), SubscriptionState.grace);
      expect(subs.daysText(paid), 'Grace: 14 days left to renew');
      now = DateTime.utc(2027, 1, 18, 12);
      expect(subs.daysText(paid), 'Grace: 1 day left to renew');
      now = DateTime.utc(2027, 1, 19, 12);
      expect(subs.stateOf(paid), SubscriptionState.expired);
    });

    test('renewing in the grace runs on from today', () async {
      final s = await subs.startTrial(showroom: 'Ali Motors', email: 'ali@x.pk', pcId: 'PC-1');
      await subs.markPaid(s.id, monthly);
      now = DateTime.utc(2027, 1, 10, 12);
      expect((await subs.markPaid(s.id, monthly)).paidUntil, DateTime.utc(2027, 2, 9));
    });
  });

  group('business dates are Pakistan dates (the cleanup runs on GitHub in UTC)', () {
    test('02:00 in Pakistan on the delete date: due, though it is still the day before in UTC', () async {
      await dueTrial(); // delete date 21 Nov
      now = DateTime.utc(2026, 11, 20, 21); // 21 Nov 02:00 PKT
      expect(await subs.dueForDelete(), hasLength(1));
      now = DateTime.utc(2026, 11, 20, 18, 59); // 20 Nov 23:59 PKT
      expect(await subs.dueForDelete(), isEmpty);
    });

    test('a trial started at 01:00 Pakistan time counts from that Pakistan day', () async {
      now = DateTime.utc(2026, 12, 4, 20); // 5 Dec 01:00 PKT
      final s = await subs.startTrial(showroom: 'A', email: 'a@x.pk', pcId: 'PC-1');
      expect(s.trialStartedOn, DateTime.utc(2026, 12, 5));
    });
  });
}

/// A store where a test can run something in the middle of another action,
/// as a second process would, and lose a commit or its reply.
class _HookStore extends MemoryDocStore {
  final afterList = <String, Future<Object?> Function()>{};
  final beforeDelete = <String, Future<void> Function()>{};
  bool loseNextCommitReply = false;
  bool failNextCommit = false;

  @override
  Future<List<StoredDoc>> list(String collectionPath) async {
    final result = await super.list(collectionPath);
    final hook = afterList.remove(collectionPath);
    if (hook != null) await hook();
    return result;
  }

  @override
  Future<void> delete(String path) async {
    final hook = beforeDelete.remove(path);
    if (hook != null) await hook();
    return super.delete(path);
  }

  @override
  Future<bool> commit(List<DocWrite> writes) async {
    if (failNextCommit) {
      failNextCommit = false;
      throw StateError('connection closed');
    }
    final ok = await super.commit(writes);
    if (loseNextCommitReply) {
      loseNextCommitReply = false;
      throw StateError('connection closed after the write');
    }
    return ok;
  }
}
// Authored by: Moazzam Samoo
