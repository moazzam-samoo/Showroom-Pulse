import 'package:license_admin/firestore_rest.dart';
import 'package:license_admin/plan_repository.dart';
import 'package:license_admin/subscription_repository.dart';
import 'package:test/test.dart';

/// Plan Task 1b, §A step 1: a member doc (`workspaces/<ws>/members/<uid>`)
/// is never deleted by a revoke or a billing action, so a revoked phone can
/// never be paired again with the same login. Only the delete of the whole
/// online copy removes member docs.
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

  Future<Subscription> trial(String name, {DateTime? on}) =>
      repo.startTrial(showroom: name, email: '$name@x.pk', pcId: 'PC-$name', startedOn: on);

  void phones(String ws) {
    store.docs['workspaces/$ws'] = {'changeSeq': 1};
    store.docs['workspaces/$ws/members/phone-1'] = {'name': 'Pixel 7', 'status': 'active'};
    store.docs['workspaces/$ws/members/phone-2'] = {'name': 'SM-A175F', 'status': 'revoked'};
  }

  Iterable<String> members(String ws) => store.docs.keys.where((k) => k.startsWith('workspaces/$ws/members/'));

  test('revoke sets revoked and never deletes the member doc: billing actions leave members alone', () async {
    final plan = await plans.add(const PlanInput(name: 'M', prices: {BillingPeriod.monthly: 3000}));
    final s = await trial('ali');
    phones(s.id);
    await repo.setPaymentPending(s.id, true);
    await repo.setPaymentPending(s.id, false);
    await repo.markPaid(s.id, plan.id);
    store.docs['pairings/111111'] = {'ws': s.id, 'status': 'paired', 'createdAt': DateTime.utc(2026, 12, 1)};
    await repo.removeOldPairings();
    await repo.cleanup(); // paid: not due
    expect(members(s.id), hasLength(2));
    expect(store.docs['workspaces/${s.id}/members/phone-2']!['status'], 'revoked');
  });

  test('only the workspace delete removes member docs', () async {
    final due = await trial('due', on: DateTime.utc(2026, 11, 1));
    final kept = await trial('kept');
    phones(due.id);
    phones(kept.id);
    await repo.cleanup();
    expect(members(due.id), isEmpty);
    expect(members(kept.id), hasLength(2));
  });
}
// Authored by: Moazzam Samoo
