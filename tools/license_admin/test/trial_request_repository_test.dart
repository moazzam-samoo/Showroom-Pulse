import 'package:license_admin/auth_admin.dart';
import 'package:license_admin/firestore_rest.dart';
import 'package:license_admin/plan_repository.dart';
import 'package:license_admin/subscription_repository.dart';
import 'package:license_admin/trial_request_repository.dart';
import 'package:test/test.dart';

/// Option A (owner decision, 2026-12-05): the Windows app asks for a trial,
/// the developer approves it in the License Manager, which starts the trial
/// and gives the owner's login its workspace claims.
void main() {
  late MemoryDocStore store;
  late MemoryAuthUsers auth;
  late SubscriptionRepository subs;
  late TrialRequestRepository requests;
  var today = DateTime.utc(2026, 12, 5);

  setUp(() {
    today = DateTime.utc(2026, 12, 5);
    store = MemoryDocStore();
    auth = MemoryAuthUsers();
    subs = SubscriptionRepository(store, PlanRepository(store, clock: () => today), clock: () => today, auth: auth);
    requests = TrialRequestRepository(store, subs, auth, clock: () => today);
  });

  /// What the Windows app writes after the owner signs up.
  void ask(String uid, {String email = 'ali@x.pk', String pc = 'PC-1', String showroom = 'Ali Motors', DateTime? at}) {
    auth.add(uid, email);
    store.docs['trial_requests/$uid'] = {
      'showroom': showroom,
      'owner': 'Ali',
      'phone': '0300-1234567',
      'email': email,
      'pcId': pc,
      'branchId': 'branch-main',
      'status': 'pending',
      'createdAt': at ?? DateTime.utc(2026, 12, 5, 9),
    };
  }

  test('approve starts the trial, gives the login its workspace, marks the request', () async {
    ask('u1');
    final s = await requests.approve('u1');

    expect((s.showroom, s.email, s.pcId, s.ownerUid, s.branchId), ('Ali Motors', 'ali@x.pk', 'PC-1', 'u1', 'branch-main'));
    expect(subs.stateOf(s), SubscriptionState.trial);
    expect(auth.claims['u1'], {'ws': s.id, 'branch': 'branch-main', 'role': 'authority', 'device': 'PC-1'});
    final r = store.docs['trial_requests/u1']!;
    expect((r['status'], r['workspace']), ('approved', s.id));
    expect(await requests.pending(), isEmpty);
  });

  test('approve cut off after the trial started (network): Approve again finishes it, same workspace', () async {
    final cut = _CutStore();
    subs = SubscriptionRepository(cut, PlanRepository(cut, clock: () => today), clock: () => today, auth: auth);
    requests = TrialRequestRepository(cut, subs, auth, clock: () => today);
    auth.add('u1', 'ali@x.pk');
    cut.docs['trial_requests/u1'] = {
      'showroom': 'Ali Motors',
      'email': 'ali@x.pk',
      'pcId': 'PC-1',
      'branchId': 'branch-main',
      'status': 'pending',
    };
    cut
      ..cutNext = 'trial_requests/'
      ..cuts = 2; // the write and its retry are both lost
    await expectLater(requests.approve('u1'), throwsA(isA<StateError>()));
    expect(cut.docs['trial_requests/u1']!['status'], 'pending');

    final s = await requests.approve('u1');
    expect(cut.docs.keys.where((k) => k.startsWith('subscriptions/')), ['subscriptions/${s.id}']);
    expect((cut.docs['trial_requests/u1']!['status'], cut.docs['trial_requests/u1']!['workspace']), ('approved', s.id));
    expect(auth.claims['u1']!['ws'], s.id);
  });

  group('a paid plan, paid with the request (pay first, then approve)', () {
    late String sixMonths;
    setUp(() async {
      sixMonths = (await PlanRepository(store, clock: () => today)
              .add(const PlanInput(name: '6 Months', prices: {BillingPeriod.sixMonths: 8000})))
          .id;
    });

    void askPaid(String uid, {String pc = 'PC-1', String email = 'ali@x.pk'}) {
      ask(uid, pc: pc, email: email);
      store.docs['trial_requests/$uid']!.addAll({
        'planId': sixMonths,
        'planName': '6 Months',
        'amountPkr': 6400,
        'method': 'jazzCash',
        'tid': 'TX-77',
        'image': 'AAAA',
      });
    }

    test('the request shows the plan, amount, way and TID', () async {
      askPaid('u1');
      final r = (await requests.pending()).single;
      expect((r.planName, r.amountPkr, r.method, r.tid, r.paid, r.hasReceipt),
          ('6 Months', 6400, 'jazzCash', 'TX-77', true, true));
    });

    test('approve: the plan is paid from today, no free trial is used, the login gets its workspace', () async {
      askPaid('u1');
      final s = await requests.approve('u1');
      expect(subs.stateOf(s), SubscriptionState.active);
      expect(s.paidUntil, DateTime.utc(2027, 6, 3));
      expect(s.planName, '6 Months');
      expect(store.docs.keys.where((k) => k.startsWith('trials/')), isEmpty, reason: 'the free trial stays unused');
      expect(auth.claims['u1']!['ws'], s.id);
      expect(store.docs['trial_requests/u1']!['status'], 'approved');
    });

    test('a PC that already had its free trial can still start a paid plan', () async {
      ask('u0', email: 'old@x.pk');
      await requests.approve('u0');
      askPaid('u1');
      expect(subs.stateOf(await requests.approve('u1')), SubscriptionState.active);
    });

    test('a paid approval can resume after assigning Firebase claims fails', () async {
      final failing = _FailingClaims()..add('u1', 'ali@x.pk');
      subs = SubscriptionRepository(store, PlanRepository(store, clock: () => today), clock: () => today, auth: failing);
      requests = TrialRequestRepository(store, subs, failing, clock: () => today);
      askPaid('u1');

      await expectLater(requests.approve('u1'), throwsStateError);
      final workspace = store.docs.entries.singleWhere((e) => e.key.startsWith('paid_starts/')).value['workspace'];
      expect((await requests.pending()).single.id, 'u1');

      failing.fail = false;
      final approved = await requests.approve('u1');

      expect(approved.id, workspace);
      expect(approved.paidUntil, DateTime.utc(2027, 6, 3));
      expect((await subs.list()).map((s) => s.id), [workspace]);
      expect(failing.claims['u1']!['ws'], workspace);
      expect(await requests.pending(), isEmpty);
    });

    test('a paid request can recover a reservation left by an older failed approval', () async {
      askPaid('u1');
      final request = (await requests.pending()).single;
      final reservation = 'paid_starts/u1_${request.createdAt.millisecondsSinceEpoch}';
      await store.set(reservation, {'workspace': 'ws-removed'});

      final approved = await requests.approve('u1');

      expect(approved.paidUntil, DateTime.utc(2027, 6, 3));
      expect((await store.get(reservation))!['workspace'], approved.id);
      expect((await subs.list()).map((s) => s.id), [approved.id]);
    });

    test('Approve pressed again after a cut: the period is credited once', () async {
      final cut = _CutStore();
      subs = SubscriptionRepository(cut, PlanRepository(cut, clock: () => today), clock: () => today, auth: auth);
      requests = TrialRequestRepository(cut, subs, auth, clock: () => today);
      final plan = (await PlanRepository(cut, clock: () => today)
              .add(const PlanInput(name: '6 Months', prices: {BillingPeriod.sixMonths: 8000})))
          .id;
      auth.add('u1', 'ali@x.pk');
      cut.docs['trial_requests/u1'] = {
        'showroom': 'Ali Motors',
        'email': 'ali@x.pk',
        'pcId': 'PC-1',
        'branchId': 'branch-main',
        'status': 'pending',
        'planId': plan,
        'planName': '6 Months',
        'amountPkr': 6400,
        'method': 'jazzCash',
        'tid': 'TX-77',
      };
      cut.cutNext = 'trial_requests/';
      cut.cuts = 2; // the write and its retry are both lost
      await expectLater(requests.approve('u1'), throwsA(isA<StateError>()));
      final s = await requests.approve('u1');
      expect(s.paidUntil, DateTime.utc(2027, 6, 3), reason: '180 days once, not 360');
    });

    test('the decision is written as status fields only: the receipt picture is not sent again (N11)', () async {
      final rec = _CutStore();
      subs = SubscriptionRepository(rec, PlanRepository(rec, clock: () => today), clock: () => today, auth: auth);
      requests = TrialRequestRepository(rec, subs, auth, clock: () => today);
      final plan = (await PlanRepository(rec, clock: () => today)
              .add(const PlanInput(name: '6 Months', prices: {BillingPeriod.sixMonths: 8000})))
          .id;
      auth.add('u1', 'ali@x.pk');
      rec.docs['trial_requests/u1'] = {
        'showroom': 'Ali Motors',
        'email': 'ali@x.pk',
        'pcId': 'PC-1',
        'branchId': 'branch-main',
        'status': 'pending',
        'createdAt': DateTime.utc(2026, 12, 5, 9),
        'planId': plan,
        'planName': '6 Months',
        'amountPkr': 6400,
        'method': 'jazzCash',
        'tid': 'TX-77',
        'image': 'A' * 62000,
      };
      final s = await requests.approve('u1');
      expect(rec.fullWrites.where((p) => p.startsWith('trial_requests/')), isEmpty);
      final r = rec.docs['trial_requests/u1']!;
      expect((r['status'], r['workspace'], (r['image'] as String).length), ('approved', s.id, 62000));
      expect(r['createdAt'], DateTime.utc(2026, 12, 5, 9));

      rec.docs['trial_requests/u2'] = {...rec.docs['trial_requests/u1']!, 'status': 'pending'};
      auth.add('u2', 'ali@x.pk');
      await requests.reject('u2', 'TID not found');
      expect(rec.fullWrites.where((p) => p.startsWith('trial_requests/')), isEmpty);
      expect((rec.docs['trial_requests/u2']!['image'] as String).length, 62000);
    });

    test('the decision write fails once (Google answered 400): it is tried again and Approve finishes', () async {
      final cut = _CutStore();
      subs = SubscriptionRepository(cut, PlanRepository(cut, clock: () => today), clock: () => today, auth: auth);
      requests = TrialRequestRepository(cut, subs, auth, clock: () => today);
      auth.add('u1', 'ali@x.pk');
      cut.docs['trial_requests/u1'] = {
        'showroom': 'Ali Motors',
        'email': 'ali@x.pk',
        'pcId': 'PC-1',
        'branchId': 'branch-main',
        'status': 'pending',
      };
      cut.cutNext = 'trial_requests/';
      final s = await requests.approve('u1');
      expect(cut.docs['trial_requests/u1']!['status'], 'approved');
      expect(auth.claims['u1']!['ws'], s.id);
    });

    test('reject (a wrong TID): the owner sees the reason and can pay again', () async {
      askPaid('u1');
      await requests.reject('u1', 'TID not found, please check');
      expect(store.docs['trial_requests/u1']!['reason'], 'TID not found, please check');
      expect(store.docs.keys.where((k) => k.startsWith('subscriptions/')), isEmpty);
    });
  });

  test('another login on the same PC still cannot get a second trial', () async {
    ask('u1');
    await requests.approve('u1');
    ask('u2', email: 'b@x.pk');
    await expectLater(requests.approve('u2'), throwsA(isA<ArgumentError>()));
  });

  test('a Lifetime customer is found from its offline license, not from what the app says', () async {
    store.docs['showrooms/a'] = {'name': 'Ali Motors', 'plan': 'offline', 'devices': ['PC-1'], 'disabled': false};
    store.docs['showrooms/b'] = {'name': 'Cloud', 'plan': 'online', 'devices': ['PC-2'], 'disabled': false};
    store.docs['showrooms/c'] = {'name': 'Off', 'plan': 'offline', 'devices': ['PC-3'], 'disabled': true};
    ask('u1');
    ask('u2', email: 'b@x.pk', pc: 'pc-2');
    ask('u3', email: 'c@x.pk', pc: 'PC-3');
    expect((await requests.approve('u1')).lifetime, isTrue);
    expect((await requests.approve('u2')).lifetime, isFalse);
    expect((await requests.approve('u3')).lifetime, isFalse);
  });

  test('refused while the email is not verified, or does not match the login', () async {
    ask('u1');
    auth.add('u1', 'ali@x.pk', verified: false);
    await expectLater(requests.approve('u1'),
        throwsA(isA<ArgumentError>().having((e) => e.message, 'message', contains('not verified'))));
    ask('u2', email: 'b@x.pk', pc: 'PC-2');
    auth.add('u2', 'other@x.pk');
    await expectLater(requests.approve('u2'), throwsA(isA<ArgumentError>()));
    expect(await subs.list(), isEmpty);
    expect(auth.claims, isEmpty);
    expect((await requests.pending()).length, 2);
  });

  test('a PC that already had a trial: the error is shown and the request stays pending', () async {
    await subs.startTrial(showroom: 'Old', email: 'old@x.pk', pcId: 'PC-1');
    ask('u1');
    await expectLater(requests.approve('u1'),
        throwsA(isA<ArgumentError>().having((e) => e.message, 'message', contains('already had a free trial'))));
    expect((await requests.pending()).single.id, 'u1');
  });

  test('if the claims cannot be set, the new trial is taken back (nothing half done)', () async {
    final failing = _FailingClaims()..add('u1', 'ali@x.pk');
    subs = SubscriptionRepository(store, PlanRepository(store, clock: () => today), clock: () => today, auth: failing);
    requests = TrialRequestRepository(store, subs, failing, clock: () => today);
    ask('u1');
    failing.add('u1', 'ali@x.pk');
    await expectLater(requests.approve('u1'), throwsA(isA<StateError>()));
    expect(await subs.list(), isEmpty);
    expect(store.docs.keys.where((k) => k.startsWith('trials/')), isEmpty);
    expect((await requests.pending()).single.id, 'u1');
  });

  test('reject needs a reason; the app shows it', () async {
    ask('u1');
    await expectLater(requests.reject('u1', ' '), throwsA(isA<ArgumentError>()));
    await requests.reject('u1', 'Please call us first');
    final r = store.docs['trial_requests/u1']!;
    expect((r['status'], r['reason']), ('rejected', 'Please call us first'));
    await expectLater(requests.approve('u1'), throwsA(isA<ArgumentError>()));
  });

  test('pending requests, oldest first', () async {
    ask('u2', email: 'b@x.pk', pc: 'PC-2', showroom: 'B', at: DateTime.utc(2026, 12, 5, 10));
    ask('u1', email: 'a@x.pk', pc: 'PC-1', showroom: 'A', at: DateTime.utc(2026, 12, 5, 8));
    ask('u3', email: 'c@x.pk', pc: 'PC-3', showroom: 'C');
    await requests.reject('u3', 'no');
    expect((await requests.pending()).map((r) => r.showroom), ['A', 'B']);
  });

  group('claims follow the subscription', () {
    test('deleting the online copy takes the workspace away; Mark paid does not bring it back', () async {
      ask('u1');
      final s = await requests.approve('u1');
      final plan = await PlanRepository(store).add(const PlanInput(name: 'M', prices: {BillingPeriod.monthly: 3000}));

      today = DateTime.utc(2026, 12, 21); // trial over, not paid
      await subs.deleteNow(s.id);
      expect(auth.claims['u1'], isEmpty);

      await expectLater(subs.markPaid(s.id, plan.id), throwsA(isA<ArgumentError>()));
      expect(auth.claims['u1'], isEmpty);
    });

    test('removing an entry takes the workspace away too', () async {
      ask('u1');
      final s = await requests.approve('u1');
      await subs.removeEntry(s.id);
      expect(auth.claims['u1'], isEmpty);
    });

    test('syncUntil tells the security rules until when sync is allowed', () async {
      ask('u1');
      final s = await requests.approve('u1');
      expect(store.docs['subscriptions/${s.id}']!['syncUntil'], DateTime.utc(2026, 12, 19, 19));
      final plan = await PlanRepository(store).add(const PlanInput(name: 'M', prices: {BillingPeriod.monthly: 3000}));
      await subs.markPaid(s.id, plan.id);
      expect(store.docs['subscriptions/${s.id}']!['syncUntil'], DateTime.utc(2027, 1, 18, 19),
          reason: 'the last paid day is 4 Jan, then 14 days of grace');
    });
  });
}

/// A store whose next write under [cutNext] is lost (the network drops).
/// Also records the paths written whole ([set]).
class _CutStore extends MemoryDocStore {
  String? cutNext;
  int cuts = 1;
  final fullWrites = <String>[];

  void _maybeCut(String path) {
    final c = cutNext;
    if (c != null && path.startsWith(c)) {
      if (--cuts <= 0) cutNext = null;
      throw StateError('connection closed');
    }
  }

  @override
  Future<void> set(String path, Map<String, Object?> data) async {
    _maybeCut(path);
    fullWrites.add(path);
    return super.set(path, data);
  }

  @override
  Future<void> update(String path, Map<String, Object?> fields) async {
    _maybeCut(path);
    return super.update(path, fields);
  }
}

class _FailingClaims extends MemoryAuthUsers {
  bool fail = true;

  @override
  Future<void> setClaims(String uid, SyncClaims? c) async {
    if (fail) throw StateError('Auth is down');
    await super.setClaims(uid, c);
  }
}
// Authored by: Moazzam Samoo
