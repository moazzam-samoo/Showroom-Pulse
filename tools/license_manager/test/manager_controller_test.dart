import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:license_admin/auth_admin.dart';
import 'package:license_admin/firestore_rest.dart';
import 'package:license_admin/payment_proof_repository.dart';
import 'package:license_admin/plan_repository.dart';
import 'package:license_admin/showroom_repository.dart';
import 'package:license_admin/subscription_repository.dart';
import 'package:license_admin/trial_request_repository.dart';
import 'package:license_manager/src/app.dart';
import 'package:license_manager/src/config.dart';
import 'package:license_manager/src/manager_controller.dart';
import 'package:showroom_license/showroom_license.dart';

/// Firestore requests are recorded by collection. Writes and targeted reads
/// still run through the real repositories.
class _TrackedStore extends MemoryDocStore {
  final listed = <String>[];
  final unavailable = <String>{};
  void Function(String, Map<String, Object?>)? afterUpdate;
  void Function(List<DocWrite>)? afterCommit;

  @override
  Future<List<StoredDoc>> list(String collectionPath) {
    listed.add(collectionPath);
    if (unavailable.contains(collectionPath)) {
      return Future.error(StateError('Cannot list $collectionPath'));
    }
    return super.list(collectionPath);
  }

  @override
  Future<void> update(String path, Map<String, Object?> fields) async {
    await super.update(path, fields);
    afterUpdate?.call(path, fields);
  }

  @override
  Future<bool> commit(List<DocWrite> writes) async {
    final committed = await super.commit(writes);
    if (committed) afterCommit?.call(writes);
    return committed;
  }
}

void main() {
  final today = DateTime.utc(2026, 12, 7);
  final keys = LicenseKeys.generate();
  late _TrackedStore store;
  late MemoryAuthUsers auth;
  late PlanRepository plans;
  late SubscriptionRepository subs;
  late ManagerController controller;

  setUp(() {
    store = _TrackedStore();
    auth = MemoryAuthUsers();
    plans = PlanRepository(store, clock: () => today);
    subs = SubscriptionRepository(store, plans, auth: auth, clock: () => today);
    controller = ManagerController(
      repository: ShowroomRepository(
        store,
        privateKey: keys.privateKey,
        clock: () => today,
      ),
      planRepository: plans,
      subscriptionRepository: subs,
      trialRequestRepository: TrialRequestRepository(
        store,
        subs,
        auth,
        clock: () => today,
      ),
      paymentProofRepository: PaymentProofRepository(
        store,
        subs,
        clock: () => today,
      ),
    );
  });

  tearDown(() => controller.dispose());

  Future<Subscription> trial() => subs.startTrial(
    showroom: 'Sample Motors',
    email: 'owner@example.test',
    pcId: 'PC-1',
  );

  test(
    'approval immediately shows the subscription without a second request or subscription scan',
    () async {
      auth.add('owner', 'owner@example.test');
      await store.set('trial_requests/owner', {
        'showroom': 'Sample Motors',
        'email': 'owner@example.test',
        'pcId': 'PC-1',
        'branchId': 'main',
        'status': 'pending',
      });
      await controller.refresh();
      expect(controller.trialRequests.single.id, 'owner');
      store.listed.clear();
      store.afterUpdate = (path, fields) {
        if (path == 'trial_requests/owner' && fields['status'] == 'approved') {
          store.unavailable.addAll(['subscriptions', 'trial_requests']);
        }
      };

      final approved = await controller.approveRequest('owner');

      expect(controller.busy, isFalse);
      expect(controller.trialRequests, isEmpty);
      expect(controller.subscriptions.single.id, approved.id);
      expect(store.listed.where((p) => p == 'subscriptions').length, 1);
      expect(store.listed, isNot(contains('trial_requests')));
    },
  );

  test(
    'accepted payment uses the saved subscription even if collection reads are offline',
    () async {
      final s = await trial();
      final plan = await plans.add(
        const PlanInput(name: 'Basic', prices: {BillingPeriod.monthly: 1500}),
      );
      await store.set('payment_proofs/${s.id}', {
        'planId': plan.id,
        'planName': 'Basic',
        'period': 'monthly',
        'amountPkr': 1500,
        'method': 'bank',
        'tid': 'REF1',
        'status': 'sent',
        'sentAt': today,
      });
      await controller.refresh();
      expect(controller.payments.single.workspace, s.id);
      store.listed.clear();
      store.afterCommit = (writes) {
        if (writes.any(
          (w) =>
              w.path == 'payment_proofs/${s.id}' && w.data?['status'] == 'paid',
        )) {
          store.unavailable.addAll(['subscriptions', 'payment_proofs']);
        }
      };

      final paid = await controller.acceptPayment(s.id);

      expect(controller.busy, isFalse);
      expect(controller.payments, isEmpty);
      expect(controller.subscriptions.single.paidUntil, paid.paidUntil);
      expect(store.listed, isNot(contains('subscriptions')));
      expect(store.listed, isNot(contains('payment_proofs')));
    },
  );

  test(
    'a refused trial keeps its original error and leaves the admin controls usable',
    () async {
      await trial();
      await controller.refresh();
      store.unavailable.add('subscriptions');

      await expectLater(
        controller.startTrial(
          showroom: 'Duplicate',
          email: 'owner2@example.test',
          pcId: 'PC-1',
        ),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            contains('already had a free trial'),
          ),
        ),
      );

      expect(controller.busy, isFalse);
      expect(controller.subscriptions.single.showroom, 'Sample Motors');
    },
  );

  test('refresh failure appears in the app and can be retried', () async {
    store.unavailable.add('showrooms');
    await controller.refresh();
    expect(controller.busy, isFalse);
    expect(controller.error, contains('Cannot list showrooms'));

    store.unavailable.clear();
    await controller.refresh();
    expect(controller.error, isNull);
  });

  testWidgets(
    'the admin window and setup show the new title and product mark',
    (tester) async {
      final setup = ManagerController();
      addTearDown(setup.dispose);
      await tester.pumpWidget(
        LicenseManagerApp(controller: setup, config: ManagerConfig.defaults),
      );
      await tester.pumpAndSettle();

      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.title, 'Showroom Pulse Admin');
      expect(find.text('Showroom Pulse Admin'), findsOneWidget);
      expect(find.byKey(const Key('admin-brand-mark')), findsOneWidget);
    },
  );
}
