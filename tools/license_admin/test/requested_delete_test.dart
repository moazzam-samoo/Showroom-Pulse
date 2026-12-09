import 'package:license_admin/auth_admin.dart';
import 'package:license_admin/firestore_rest.dart';
import 'package:license_admin/plan_repository.dart';
import 'package:license_admin/subscription_repository.dart';
import 'package:test/test.dart';

void main() {
  const id = 'ws-requested1';
  const name = 'Test Showroom';
  const ref = 'email-42';
  late CutStore store;
  late MemoryAuthUsers auth;
  late SubscriptionRepository repository;

  setUp(() {
    store = CutStore();
    auth = MemoryAuthUsers()..add('owner', 'owner@example.test');
    repository = SubscriptionRepository(store, PlanRepository(store),
        auth: auth, clock: () => DateTime.utc(2026, 12, 8));
    store.docs.addAll({
      'subscriptions/$id': Subscription(
              id: id,
              showroom: name,
              email: 'owner@example.test',
              pcId: 'test-pc',
              lifetime: false,
              trialStartedOn: DateTime.utc(2026, 12, 1),
              trialEndsAt: DateTime.utc(2026, 12, 15),
              deleteAt: DateTime.utc(2026, 12, 20),
              paidUntil: DateTime.utc(2027, 1, 8),
              ownerUid: 'owner',
              paymentPending: true)
          .toDoc(),
      'trial_requests/owner': {'workspace': id, 'status': 'approved'},
      'workspaces/$id': {'changeSeq': 1},
      'workspaces/$id/members/phone': {'status': 'active'},
      'workspaces/$id/records/record': {'seq': 1},
      'pairings/to-delete': {'ws': id},
      'pairings/other': {'ws': 'ws-unrelated'},
      'payment_proofs/$id': {'status': 'sent', 'image': 'receipt'},
      'trials/pc_test-pc': {'workspace': id},
      'trials/email_owner@example.test': {'workspace': id},
      'billing_log/payment': {'action': 'paid'},
    });
  });

  Future<int> delete({String confirmed = name}) => repository
      .deleteOnRequest(id, requestRef: ref, confirmedShowroomName: confirmed);

  void expectCompleted() {
    expect(store.docs.keys.where((key) => key.startsWith('workspaces/$id')),
        isEmpty);
    expect(store.docs['payment_proofs/$id'], isNull);
    expect(store.docs['pairings/to-delete'], isNull);
    expect(store.docs['pairings/other'], isNotNull);
    expect(store.docs['trial_requests/owner'], isNull);
    expect(auth.users['owner'], isNull);
    expect(store.docs['trials/pc_test-pc'], isNotNull);
    expect(store.docs['trials/email_owner@example.test'], isNotNull);
    expect(store.docs['billing_log/payment'], isNotNull);
    final log = store.docs['billing_log/requested_delete_$id'];
    expect(log?['detail'], ref);
    expect(store.docs['subscriptions/$id']?['deletedOnRequest'], ref);
    expect(store.docs['subscriptions/$id']?['deleting'], false);
  }

  test(
      'requires the exact name and allows a paid plan with a waiting payment proof',
      () async {
    await expectLater(delete(confirmed: 'wrong'), throwsArgumentError);
    expect(store.docs['workspaces/$id'], isNotNull);
    expect(await delete(), 3);
    expectCompleted();
    expect(await repository.resumeRequestedDelete(id), 3);
    expect(
        store.docs.keys.where((path) => path.startsWith('billing_log/')).length,
        2);
  });

  test('a login linked to another workspace stops before data is removed',
      () async {
    store.docs['subscriptions/ws-other'] = {
      ...store.docs['subscriptions/$id']!,
      'showroom': 'Another showroom',
    };
    await expectLater(delete(), throwsStateError);
    expect(store.docs['subscriptions/$id']?['deleting'], false);
    expect(store.docs['workspaces/$id/records/record'], isNotNull);
    expect(auth.users['owner'], isNotNull);
  });

  for (final (i, step) in [
    'start',
    'closeRequest',
    'workspace',
    'pairings',
    'proofs',
    'claims',
    'login',
    'requestDoc'
  ].indexed) {
    test('cleanup resumes after $step', () async {
      store.cutAfter = step;
      await expectLater(delete(), throwsStateError);
      final marker = store.docs['subscriptions/$id']?['deleteRequest'] as Map;
      expect(marker['done'], hasLength(i + 1));
      if (i == 0) expect(store.docs['workspaces/$id'], isNotNull);
      if (i == 1) {
        expect(store.docs['trial_requests/owner']?['status'], 'closed');
        expect(store.docs['workspaces/$id'], isNotNull);
      }
      if (step == 'login')
        expect(store.docs['trial_requests/owner']?['deletedOnRequest'], isTrue);
      store.cutAfter = null;
      await repository.cleanup();
      expectCompleted();
    });
  }
}

class CutStore extends MemoryDocStore {
  String? cutAfter;

  @override
  Future<bool> commit(List<DocWrite> writes) async {
    final committed = await super.commit(writes);
    if (committed && cutAfter != null) {
      for (final write in writes) {
        final marker = write.data?['deleteRequest'];
        if (marker is Map && (marker['done'] as List).last == cutAfter) {
          throw StateError('Simulated interruption after commit');
        }
      }
    }
    return committed;
  }
}
// Authored by: Moazzam Samoo
