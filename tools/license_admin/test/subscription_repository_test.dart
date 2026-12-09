import 'package:license_admin/firestore_rest.dart';
import 'package:license_admin/plan_repository.dart';
import 'package:license_admin/subscription_repository.dart';
import 'package:test/test.dart';

/// Online showrooms: free trial, payment, and the automatic delete of the
/// cloud copy after an unpaid trial (plan §4.6).
void main() {
  late MemoryDocStore store;
  late PlanRepository plans;
  late SubscriptionRepository repo;
  var today = DateTime.utc(2026, 12, 5);

  setUp(() {
    today = DateTime.utc(2026, 12, 5);
    store = MemoryDocStore();
    plans = PlanRepository(store, clock: () => today);
    repo = SubscriptionRepository(store, plans, clock: () => today);
  });

  Future<Subscription> trial({String name = 'Ali Motors', String email = 'ali@x.pk', String pc = 'PC-1', bool lifetime = false, DateTime? on}) =>
      repo.startTrial(showroom: name, email: email, pcId: pc, lifetime: lifetime, startedOn: on);

  /// Some synced data of a workspace, as the PC publisher writes it.
  void seed(String ws, {int records = 3, int commands = 1}) {
    store.docs['workspaces/$ws'] = {'changeSeq': records};
    for (var i = 0; i < records; i++) {
      store.docs['workspaces/$ws/records/bike_$i'] = {'seq': i + 1};
    }
    for (var i = 0; i < commands; i++) {
      store.docs['workspaces/$ws/commands/c$i'] = {'status': 'applied'};
    }
  }

  group('start trial', () {
    test('uses the trial settings: 15 days, delete 5 days after', () async {
      final s = await trial(lifetime: true);
      expect(s.id, matches(RegExp(r'^ws-[a-z0-9]{10}$')));
      expect((s.trialEndsAt, s.deleteAt), (DateTime.utc(2026, 12, 20), DateTime.utc(2026, 12, 25)));
      expect((s.showroom, s.email, s.pcId, s.lifetime), ('Ali Motors', 'ali@x.pk', 'PC-1', true));
      expect(store.docs['subscriptions/${s.id}']!['trialEndsAt'], '2026-12-20');
      expect(repo.stateOf(s), SubscriptionState.trial);
      expect(repo.daysText(s), 'Trial: 15 days left');
    });

    test('the settings in force at the start stay with the trial', () async {
      await plans.saveConfig(const BillingConfig(trialDays: 30, deleteAfterDays: 7));
      final s = await trial();
      await plans.saveConfig(const BillingConfig(trialDays: 10, deleteAfterDays: 2));
      final again = (await repo.list()).single;
      expect((again.trialEndsAt, again.deleteAt), (s.trialEndsAt, DateTime.utc(2027, 1, 11)));
      expect(s.trialEndsAt, DateTime.utc(2027, 1, 4));
    });

    test('one trial per PC and per email (spaces and case ignored)', () async {
      await trial();
      await expectLater(trial(email: 'other@x.pk'), throwsA(isA<ArgumentError>()));
      await expectLater(trial(pc: 'PC-2', email: ' ALI@x.pk '), throwsA(isA<ArgumentError>()));
      await trial(pc: 'PC-2', email: 'new@x.pk', name: 'New Autos');
      expect((await repo.list()).length, 2);
    });

    test('name, email and PC are checked; the start may be back-dated but not in the future', () async {
      await expectLater(trial(name: ' '), throwsA(isA<ArgumentError>()));
      await expectLater(trial(email: 'nope'), throwsA(isA<ArgumentError>()));
      await expectLater(trial(pc: ' '), throwsA(isA<ArgumentError>()));
      await expectLater(trial(on: DateTime.utc(2026, 12, 6)), throwsA(isA<ArgumentError>()));
      final s = await trial(on: DateTime.utc(2026, 11, 1));
      expect(s.trialEndsAt, DateTime.utc(2026, 11, 16));
    });
  });

  group('states', () {
    test('trial → ending → unpaid → due for delete', () async {
      final s = await trial();
      today = DateTime.utc(2026, 12, 17);
      expect((repo.stateOf(s), repo.daysText(s)), (SubscriptionState.trialEnding, 'Trial: 3 days left'));
      today = DateTime.utc(2026, 12, 20);
      expect((repo.stateOf(s), repo.daysText(s)), (SubscriptionState.unpaid, 'Unpaid: online copy deleted in 5 days'));
      today = DateTime.utc(2026, 12, 24);
      expect(repo.daysText(s), 'Unpaid: online copy deleted in 1 day');
      today = DateTime.utc(2026, 12, 25);
      expect((repo.stateOf(s), repo.daysText(s)), (SubscriptionState.deleteDue, 'Due for delete'));
    });

    test('a waiting payment keeps an unpaid trial from the delete', () async {
      final s = await repo.setPaymentPending((await trial()).id, true);
      today = DateTime.utc(2027, 2, 1);
      expect((repo.stateOf(s), repo.daysText(s)), (SubscriptionState.unpaid, 'Payment waiting for check'));
    });

    test('the list puts the most urgent first', () async {
      final a = await trial(name: 'A', pc: 'P1', email: 'a@x.pk');
      await trial(name: 'B', pc: 'P2', email: 'b@x.pk', on: DateTime.utc(2026, 11, 1));
      await repo.markPaid(a.id, (await plans.add(const PlanInput(name: 'M', prices: {BillingPeriod.monthly: 3000}))).id);
      await trial(name: 'C', pc: 'P3', email: 'c@x.pk', on: DateTime.utc(2026, 11, 25));
      expect((await repo.list()).map((s) => s.showroom), ['B', 'C', 'A']);
    });
  });

  group('mark paid', () {
    test('sets paid-until from today, copies plan name and the price (Lifetime discount)', () async {
      final plan = await plans.add(const PlanInput(name: 'Monthly', prices: {BillingPeriod.monthly: 3000}));
      final s = await repo.setPaymentPending((await trial(lifetime: true)).id, true);
      today = DateTime.utc(2026, 12, 22);
      final p = await repo.markPaid(s.id, plan.id);

      expect(p.paidUntil, DateTime.utc(2027, 1, 21));
      expect((p.planName, p.pricePaidPkr, p.paymentPending), ('Monthly', 2400, false));
      expect((repo.stateOf(p), repo.daysText(p)), (SubscriptionState.active, 'Paid until 21 Jan 2027'));

      await plans.update(plan.id, const PlanInput(name: 'Monthly', prices: {BillingPeriod.monthly: 9999}));
      expect((await repo.list()).single.pricePaidPkr, 2400, reason: 'a later price change does not alter a paid period');
    });

    test('paying early adds to the paid period; a typed amount wins', () async {
      final plan = await plans.add(const PlanInput(name: 'Monthly', prices: {BillingPeriod.monthly: 3000}));
      final s = await trial();
      await repo.markPaid(s.id, plan.id);
      final p = await repo.markPaid(s.id, plan.id, amountPkr: 2800);
      expect(p.paidUntil, DateTime.utc(2027, 2, 3));
      expect(p.pricePaidPkr, 5800, reason: 'Rs 2,800 received + the Rs 3,000 period it runs on from (the credit of a later upgrade)');
      today = DateTime.utc(2027, 2, 4);
      expect((repo.stateOf(p), repo.daysText(p)), (SubscriptionState.grace, 'Grace: 14 days left to renew'));
      today = DateTime.utc(2027, 2, 18);
      expect((repo.stateOf(p), repo.daysText(p)), (SubscriptionState.expired, 'Expired 03 Feb 2027'));
    });

    test('paying after the delete is refused here: the owner goes online again (a new workspace)', () async {
      final plan = await plans.add(const PlanInput(name: 'Monthly', prices: {BillingPeriod.monthly: 3000}));
      final s = await trial();
      seed(s.id);
      today = DateTime.utc(2026, 12, 26);
      await repo.cleanup();
      await expectLater(repo.markPaid(s.id, plan.id), throwsA(isA<ArgumentError>()));
      expect(repo.stateOf(await repo.get(s.id)), SubscriptionState.deleted);
    });

    test('every payment is logged', () async {
      final plan = await plans.add(const PlanInput(name: 'Monthly', prices: {BillingPeriod.monthly: 3000}));
      final s = await trial();
      await repo.markPaid(s.id, plan.id);
      final log = (await store.list('billing_log')).where((d) => d.data['target'] == s.id).map((d) => d.data['action']);
      expect(log, containsAll(['trial started', 'paid']));
    });
  });

  group('delete of the cloud copy', () {
    test('cleanup deletes only workspaces due for delete, and everything in them', () async {
      final due = await trial(name: 'Due', pc: 'P1', email: 'd@x.pk', on: DateTime.utc(2026, 11, 1));
      final onTrial = await trial(name: 'Trial', pc: 'P2', email: 't@x.pk');
      final waiting = await repo.setPaymentPending(
          (await trial(name: 'Waiting', pc: 'P3', email: 'w@x.pk', on: DateTime.utc(2026, 11, 1))).id, true);
      for (final s in [due, onTrial, waiting]) {
        seed(s.id);
      }
      store.docs['licenses/P1'] = {'token': 'x'};
      store.docs['plans/p'] = {'name': 'M'};

      expect((await repo.dueForDelete()).map((s) => s.showroom), ['Due']);
      final done = await repo.cleanup();

      expect(done.single, (showroom: 'Due', documents: 5));
      expect(store.docs.keys.where((k) => k.startsWith('workspaces/${due.id}')), isEmpty);
      for (final s in [onTrial, waiting]) {
        expect(store.docs.keys.where((k) => k.startsWith('workspaces/${s.id}')).length, 5);
      }
      expect(store.docs['licenses/P1'], isNotNull);
      expect(store.docs['plans/p'], isNotNull);

      final after = (await repo.list()).singleWhere((s) => s.id == due.id);
      expect((repo.stateOf(after), after.deletedDocs), (SubscriptionState.deleted, 5));
      expect(repo.daysText(after), 'Online copy deleted 05 Dec 2026');
      expect(await repo.dueForDelete(), isEmpty, reason: 'a deleted workspace is not deleted again');
      expect(await trial(name: 'Again', pc: 'P1', email: 'again@x.pk').then((_) => true).catchError((_) => false), isFalse,
          reason: 'the trial record stays, so no second free trial');
    });

    test('delete now: allowed for an unpaid trial, refused for a trial, a paid one or a waiting payment', () async {
      final plan = await plans.add(const PlanInput(name: 'M', prices: {BillingPeriod.monthly: 3000}));
      final unpaid = await trial(name: 'U', pc: 'P1', email: 'u@x.pk', on: DateTime.utc(2026, 11, 18));
      final onTrial = await trial(name: 'T', pc: 'P2', email: 't@x.pk');
      final paid = await trial(name: 'P', pc: 'P3', email: 'p@x.pk');
      await repo.markPaid(paid.id, plan.id);
      final waiting = await trial(name: 'W', pc: 'P4', email: 'w@x.pk', on: DateTime.utc(2026, 11, 18));
      await repo.setPaymentPending(waiting.id, true);
      for (final s in [unpaid, onTrial, paid, waiting]) {
        seed(s.id);
      }

      for (final s in [onTrial, paid, waiting]) {
        await expectLater(repo.deleteNow(s.id), throwsA(isA<ArgumentError>()));
        expect(store.docs['workspaces/${s.id}'], isNotNull);
      }
      expect(await repo.deleteNow(unpaid.id), 5);
      expect(store.docs['workspaces/${unpaid.id}'], isNull);
    });

    test('paired phones are deleted with the workspace and counted', () async {
      final due = await trial(name: 'Due', pc: 'P1', email: 'd@x.pk', on: DateTime.utc(2026, 11, 1));
      store.docs['workspaces/${due.id}'] = {'changeSeq': 1};
      store.docs['workspaces/${due.id}/members/phone-1'] = {'name': 'Pixel 7', 'status': 'active'};
      expect(await repo.cloudDocCount(due.id), 2);
      await repo.cleanup();
      expect(store.docs.keys.where((k) => k.startsWith('workspaces/${due.id}')), isEmpty);
    });

    test('pairing codes older than a day are removed (a PC closed without cleaning up)', () async {
      store.docs['pairings/111111'] = {'ws': 'ws-a', 'status': 'waiting', 'createdAt': DateTime.utc(2026, 12, 3)};
      store.docs['pairings/222222'] = {'ws': 'ws-b', 'status': 'waiting', 'createdAt': today.subtract(const Duration(hours: 2))};
      expect(await repo.removeOldPairings(), 1);
      expect(store.docs.keys.where((k) => k.startsWith('pairings/')), ['pairings/222222']);
    });

    test('a workspace with no data is still marked deleted', () async {
      await trial(on: DateTime.utc(2026, 11, 1));
      expect((await repo.cleanup()).single.documents, 0);
      expect(repo.stateOf((await repo.list()).single), SubscriptionState.deleted);
    });
  });

  group('test data (manual testing only)', () {
    test('seeds sample records into an online showroom and counts them', () async {
      final s = await trial();
      expect(await repo.cloudDocCount(s.id), 0);
      await repo.seedTestData(s.id, records: 4);
      expect(await repo.cloudDocCount(s.id), 6, reason: 'workspace doc, 4 records, 1 command');
      expect(store.docs['workspaces/${s.id}/records/test_0']!['test'], isTrue);
    });

    test('refuses a workspace that is not an online showroom', () async {
      await expectLater(repo.seedTestData('ws-unknown00'), throwsA(isA<ArgumentError>()));
      expect(store.docs, isEmpty);
    });
  });

  group('nightly cleanup report (GitHub)', () {
    test('says what was deleted, or that nothing was due', () {
      expect(SubscriptionRepository.report(const []), 'Nothing to delete.');
      expect(
          SubscriptionRepository.report(const [(showroom: 'Late Autos', documents: 7), (showroom: 'Old Bikes', documents: 0)]),
          'Deleted the online copy of 2 showrooms:\n- Late Autos (7 documents)\n- Old Bikes (0 documents)');
    });

    test('without names for GitHub, whose logs may be public', () {
      expect(
          SubscriptionRepository.report(const [(showroom: 'Late Autos', documents: 7), (showroom: 'Old Bikes', documents: 0)],
              names: false),
          'Deleted the online copy of 2 showrooms (7 documents).');
    });
  });

  group('remove an entry', () {
    test('removes the row, its online data and its trial records; the PC and email may try again', () async {
      final s = await trial(lifetime: true);
      seed(s.id);
      final other = await trial(name: 'Other', pc: 'PC-9', email: 'o@x.pk');
      seed(other.id);

      final docs = await repo.removeEntry(s.id);

      expect(docs, 5);
      expect(store.docs.keys.where((k) => k.contains(s.id) && !k.startsWith('billing_log')), isEmpty);
      expect(store.docs['subscriptions/${s.id}'], isNull);
      expect(store.docs['trials/pc_PC-1'], isNull);
      expect(store.docs['trials/email_ali@x.pk'], isNull);
      expect((await repo.list()).map((x) => x.showroom), ['Other']);
      expect(store.docs.keys.where((k) => k.startsWith('workspaces/${other.id}')).length, 5);
      expect(store.docs['trials/pc_PC-9'], isNotNull);
      expect((await store.list('billing_log')).map((d) => d.data['action']), contains('entry removed'));
      await trial(); // the same PC and email can start again
    });

    test('works for a paid or an already deleted entry too', () async {
      final plan = await plans.add(const PlanInput(name: 'M', prices: {BillingPeriod.monthly: 3000}));
      final paid = await trial();
      await repo.markPaid(paid.id, plan.id);
      final gone = await trial(name: 'Gone', pc: 'P2', email: 'g@x.pk', on: DateTime.utc(2026, 11, 1));
      await repo.cleanup();
      expect(await repo.removeEntry(paid.id), 0);
      expect(await repo.removeEntry(gone.id), 0);
      expect(await repo.list(), isEmpty);
    });

    test('a missing entry is an error', () async {
      await expectLater(repo.removeEntry('ws-missing00'), throwsA(isA<ArgumentError>()));
    });
  });
}
// Authored by: Moazzam Samoo
