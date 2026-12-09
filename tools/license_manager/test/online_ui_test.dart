import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:license_admin/auth_admin.dart';
import 'package:license_admin/firestore_rest.dart';
import 'package:license_admin/license_admin.dart';
import 'package:license_admin/payment_proof_repository.dart';
import 'package:license_admin/plan_repository.dart';
import 'package:license_admin/showroom_repository.dart';
import 'package:license_admin/subscription_repository.dart';
import 'package:license_admin/trial_request_repository.dart';
import 'package:license_manager/src/app.dart';
import 'package:license_manager/src/manager_controller.dart';
import 'package:license_manager/src/online_panel.dart';
import 'package:showroom_license/showroom_license.dart';

/// The "Online" tab: online showrooms, trial, payment and the delete of an
/// unpaid trial's cloud copy (plan §4.6).
void main() {
  final keys = LicenseKeys.generate();
  final today = DateTime.utc(2026, 12, 5);
  late MemoryDocStore store;
  late PlanRepository plans;
  late SubscriptionRepository subs;
  late MemoryAuthUsers auth;
  late ManagerController controller;

  setUp(() {
    store = MemoryDocStore();
    plans = PlanRepository(store, clock: () => today);
    auth = MemoryAuthUsers();
    subs = SubscriptionRepository(store, plans, clock: () => today, auth: auth);
    controller = ManagerController(
      trialRequestRepository: TrialRequestRepository(store, subs, auth, clock: () => today),
      repository: ShowroomRepository(
        store,
        privateKey: keys.privateKey,
        clock: () => today,
      ),
      planRepository: plans,
      subscriptionRepository: subs,
      paymentProofRepository: PaymentProofRepository(store, subs, clock: () => today),
      publicKey: keys.publicKey,
    );
  });

  void seed(String ws) {
    store.docs['workspaces/$ws'] = {'changeSeq': 2};
    store.docs['workspaces/$ws/records/bike_1'] = {'seq': 1};
    store.docs['workspaces/$ws/records/bike_2'] = {'seq': 2};
  }

  Future<void> pumpOnline(WidgetTester tester, {Size size = const Size(1500, 950)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(controller.refresh);
    await tester.pumpWidget(LicenseManagerApp(controller: controller));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tab-online')));
    await tester.pumpAndSettle();
  }

  Future<void> tapAndWait(WidgetTester tester, Finder f) async {
    await tester.runAsync(() async {
      await tester.tap(f);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
  }

  Finder inRow(String showroom, Finder f) =>
      find.descendant(of: find.byKey(Key('sub-$showroom')), matching: f);

  testWidgets('the current Cloud plan is prominent and changes when the Online list is refreshed', (tester) async {
    late Subscription initial;
    late String maxId;
    await tester.runAsync(() async {
      final basic = await plans.add(const PlanInput(
        name: 'Basic',
        prices: {BillingPeriod.monthly: 1500},
      ));
      maxId = (await plans.add(const PlanInput(
        name: 'Max',
        prices: {BillingPeriod.yearly: 48000},
      ))).id;
      initial = await subs.startPaid(
        showroom: 'Sample Motors',
        email: 'owner@example.test',
        pcId: 'PC-1',
        planId: basic.id,
        period: BillingPeriod.monthly,
        lifetime: true,
      );
    });
    await pumpOnline(tester, size: const Size(680, 700));
    final plan = inRow('Sample Motors', find.byKey(const Key('onlineCloudPlan')));
    Finder planText(String value) => find.descendant(of: plan, matching: find.text(value));

    expect(planText('Current Cloud plan'), findsOneWidget);
    expect(planText('Basic'), findsOneWidget);
    expect(planText('Monthly'), findsOneWidget);
    expect(inRow('Sample Motors', find.text('Lifetime')), findsOneWidget);

    await tester.runAsync(() => subs.markPaid(initial.id, maxId, period: BillingPeriod.yearly));
    await tapAndWait(tester, find.byTooltip('Refresh'));

    expect(planText('Max'), findsOneWidget);
    expect(planText('Yearly'), findsOneWidget);
    expect(planText('Basic'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(inRow('Sample Motors', find.text('Details')));
    await tester.pumpAndSettle();
    expect(find.text('Workspace ID'), findsOneWidget);
    expect(find.text(initial.id), findsOneWidget);
    expect(find.text('PC-1'), findsOneWidget);
  });

  testWidgets('start a trial: saved and listed with the days left', (
    tester,
  ) async {
    await pumpOnline(tester);
    expect(find.text('No online showrooms yet.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('startTrial')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('trial-name')), 'Ali Motors');
    await tester.enterText(find.byKey(const Key('trial-email')), 'ali@x.pk');
    await tester.enterText(find.byKey(const Key('trial-pc')), 'pc-1');
    await tester.tap(find.byKey(const Key('trial-lifetime')));
    await tapAndWait(tester, find.byKey(const Key('trial-save')));

    final s = (await tester.runAsync(subs.list))!.single;
    expect((s.showroom, s.pcId, s.lifetime), ('Ali Motors', 'PC-1', true));
    expect(
      inRow('Ali Motors', find.text('Trial: 15 days left')),
      findsOneWidget,
    );
    expect(inRow('Ali Motors', find.text('Lifetime')), findsOneWidget);
    expect(inRow('Ali Motors', find.text('Free trial')), findsOneWidget);
  });

  testWidgets('a second trial for the same PC shows the error', (tester) async {
    await tester.runAsync(
      () => subs.startTrial(showroom: 'A', email: 'a@x.pk', pcId: 'PC-1'),
    );
    await pumpOnline(tester);
    await tester.tap(find.byKey(const Key('startTrial')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('trial-name')), 'B');
    await tester.enterText(find.byKey(const Key('trial-email')), 'b@x.pk');
    await tester.enterText(find.byKey(const Key('trial-pc')), 'PC-1');
    await tapAndWait(tester, find.byKey(const Key('trial-save')));
    expect(find.text('This PC already had a free trial.'), findsOneWidget);
  });

  testWidgets(
    'past-due trials are deleted on their own when the manager opens; a note says so',
    (tester) async {
      final due = (await tester.runAsync(
        () => subs.startTrial(
          showroom: 'Late Autos',
          email: 'l@x.pk',
          pcId: 'P1',
          startedOn: DateTime.utc(2026, 11, 1),
        ),
      ))!;
      final fresh = (await tester.runAsync(
        () =>
            subs.startTrial(showroom: 'New Autos', email: 'n@x.pk', pcId: 'P2'),
      ))!;
      seed(due.id);
      seed(fresh.id);
      await pumpOnline(tester);

      expect(
        store.docs.keys.where((k) => k.startsWith('workspaces/${due.id}')),
        isEmpty,
      );
      expect(
        store.docs.keys
            .where((k) => k.startsWith('workspaces/${fresh.id}'))
            .length,
        3,
      );
      await tester.tap(find.byKey(const Key('showDeleted')));
      await tester.pumpAndSettle();
      expect(
        inRow('Late Autos', find.text('Online copy deleted 05 Dec 2026')),
        findsOneWidget,
      );
      expect(
        find.text('Deleted automatically: Late Autos (3 documents)'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('cleanupNow')), findsNothing);
    },
  );

  testWidgets('a refresh deletes a trial that became due meanwhile', (
    tester,
  ) async {
    await pumpOnline(tester);
    final due = (await tester.runAsync(
      () => subs.startTrial(
        showroom: 'Late Autos',
        email: 'l@x.pk',
        pcId: 'P1',
        startedOn: DateTime.utc(2026, 11, 1),
      ),
    ))!;
    seed(due.id);
    await tester.runAsync(controller.refresh);
    await tester.pumpAndSettle();
    expect(store.docs['workspaces/${due.id}'], isNull);
    expect(
      find.text('Deleted automatically: Late Autos (3 documents)'),
      findsOneWidget,
    );
  });

  testWidgets(
    'mark paid: the plan price with the Lifetime discount is filled in',
    (tester) async {
      await tester.runAsync(() async {
        await plans.add(
          const PlanInput(name: 'Monthly', prices: {BillingPeriod.monthly: 3000}),
        );
        await subs.startTrial(
          showroom: 'Ali Motors',
          email: 'a@x.pk',
          pcId: 'P1',
          lifetime: true,
        );
      });
      await pumpOnline(tester);

      await tester.tap(inRow('Ali Motors', find.byKey(const Key('markPaid'))));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('paid-amount')))
            .controller!
            .text,
        '2400',
      );
      await tapAndWait(tester, find.byKey(const Key('paid-save')));

      expect(
        inRow('Ali Motors', find.text('Paid until 04 Jan 2027')),
        findsOneWidget,
      );
      expect((await tester.runAsync(subs.list))!.single.pricePaidPkr, 2400);
    },
  );

  testWidgets('mark paid: choose the category and the period; the period price is filled in', (tester) async {
    await tester.runAsync(() async {
      await plans.add(const PlanInput(
          name: 'Pro', prices: {BillingPeriod.monthly: 3000, BillingPeriod.yearly: 28000}, phones: 3));
      await subs.startTrial(showroom: 'Ali Motors', email: 'a@x.pk', pcId: 'P1');
    });
    await pumpOnline(tester);
    await tester.tap(inRow('Ali Motors', find.byKey(const Key('markPaid'))));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('paid-period-sixMonths')), findsNothing, reason: 'Pro is not sold for 6 months');
    await tapAndWait(tester, find.byKey(const Key('paid-period-yearly')));
    expect(tester.widget<TextField>(find.byKey(const Key('paid-amount'))).controller!.text, '28000');
    await tapAndWait(tester, find.byKey(const Key('paid-save')));
    final s = (await tester.runAsync(subs.list))!.single;
    expect((s.planName, s.period, s.paidUntil, s.phones), ('Pro', 'yearly', DateTime.utc(2027, 12, 5), 3));
  });

  testWidgets('mark paid: a higher category mid-plan shows the upgrade credit and fills what is due', (tester) async {
    late String pro;
    await tester.runAsync(() async {
      final basic = (await plans.add(const PlanInput(name: 'Basic', prices: {BillingPeriod.monthly: 1500}))).id;
      pro = (await plans.add(const PlanInput(name: 'Pro', prices: {BillingPeriod.monthly: 3000}))).id;
      final s = await subs.startTrial(showroom: 'Ali Motors', email: 'a@x.pk', pcId: 'P1');
      // Paid 15 days before today, for 30 days: half is left.
      store.docs['subscriptions/${s.id}']!.addAll({
        'paidUntil': '2026-12-20',
        'paidFrom': '2026-11-20',
        'planId': basic,
        'planName': 'Basic',
        'period': 'monthly',
        'pricePaidPkr': 1500,
      });
    });
    await pumpOnline(tester);
    await tester.tap(inRow('Ali Motors', find.byKey(const Key('markPaid'))));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('paid-plan')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pro').last);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('paid-quote')), findsOneWidget);
    expect(find.textContaining('Upgrade from Basic: credit Rs 750, due Rs 2,250'), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const Key('paid-amount'))).controller!.text, '2250');
    await tapAndWait(tester, find.byKey(const Key('paid-save')));
    final s = (await tester.runAsync(subs.list))!.single;
    expect((s.planId, s.paidUntil, s.pricePaidPkr), (pro, DateTime.utc(2027, 1, 4), 3000));
  });

  testWidgets(
    'receipt received protects an unpaid trial; delete now asks first',
    (tester) async {
      final a = (await tester.runAsync(
        () => subs.startTrial(
          showroom: 'Waiting',
          email: 'w@x.pk',
          pcId: 'P1',
          startedOn: DateTime.utc(2026, 11, 18),
        ),
      ))!;
      final b = (await tester.runAsync(
        () => subs.startTrial(
          showroom: 'Gone',
          email: 'g@x.pk',
          pcId: 'P2',
          startedOn: DateTime.utc(2026, 11, 18),
        ),
      ))!;
      seed(a.id);
      seed(b.id);
      await pumpOnline(tester);

      await tapAndWait(
        tester,
        inRow('Waiting', find.byKey(const Key('receipt'))),
      );
      expect(
        inRow('Waiting', find.text('Payment waiting for check')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextButton>(
              inRow('Waiting', find.byKey(const Key('deleteNow'))),
            )
            .onPressed,
        isNull,
      );

      await tester.tap(inRow('Gone', find.byKey(const Key('deleteNow'))));
      await tester.pumpAndSettle();
      await tapAndWait(tester, find.byKey(const Key('confirmDelete')));
      expect(store.docs['workspaces/${b.id}'], isNull);
      expect(store.docs['workspaces/${a.id}'], isNotNull);
    },
  );

  testWidgets('deleted entries are hidden until "Show deleted" is ticked', (tester) async {
    await tester.runAsync(() async {
      await subs.startTrial(showroom: 'Late Autos', email: 'l@x.pk', pcId: 'P1', startedOn: DateTime.utc(2026, 11, 1));
      await subs.startTrial(showroom: 'New Autos', email: 'n@x.pk', pcId: 'P2');
    });
    await pumpOnline(tester); // the late one is deleted on open

    expect(find.byKey(const Key('sub-Late Autos')), findsNothing);
    expect(find.byKey(const Key('sub-New Autos')), findsOneWidget);
    expect(find.text('Show deleted (1)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('showDeleted')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sub-Late Autos')), findsOneWidget);
  });

  testWidgets('Remove asks for the showroom name, then removes the entry for good', (tester) async {
    final s = (await tester.runAsync(() => subs.startTrial(showroom: 'Test Fresh', email: 't@x.pk', pcId: 'P1')))!;
    seed(s.id);
    await pumpOnline(tester);

    await tester.tap(inRow('Test Fresh', find.byKey(const Key('removeEntry'))));
    await tester.pumpAndSettle();
    final confirm = find.byKey(const Key('confirmRemove'));
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull, reason: 'name not typed yet');
    await tester.enterText(find.byKey(const Key('removeName')), 'Test Fresh');
    await tester.pumpAndSettle();
    await tapAndWait(tester, confirm);

    expect(find.byKey(const Key('sub-Test Fresh')), findsNothing);
    expect(store.docs.keys.where((k) => k.contains(s.id) && !k.startsWith('billing_log')), isEmpty);
    expect(store.docs['trials/pc_P1'], isNull);
    expect(find.text('No online showrooms yet.'), findsOneWidget);
  });

  void ask(String uid, String showroom, {bool verified = true}) {
    auth.add(uid, '$uid@x.pk', verified: verified);
    store.docs['trial_requests/$uid'] = {
      'showroom': showroom,
      'owner': 'Owner',
      'phone': '0300-1112223',
      'email': '$uid@x.pk',
      'pcId': 'PC-$uid',
      'branchId': 'main',
      'status': 'pending',
      'createdAt': DateTime.utc(2026, 12, 5, 9),
    };
  }

  Finder inRequest(String showroom, Finder f) =>
      find.descendant(of: find.byKey(Key('request-$showroom')), matching: f);

  testWidgets('a trial request is approved with one click: trial started, login connected', (tester) async {
    ask('u1', 'Ali Motors');
    await pumpOnline(tester);
    expect(find.text('Trial requests (1)'), findsOneWidget);
    expect(inRequest('Ali Motors', find.textContaining('u1@x.pk')), findsOneWidget);

    await tapAndWait(tester, inRequest('Ali Motors', find.byKey(const Key('approveRequest'))));

    expect(find.byKey(const Key('request-Ali Motors')), findsNothing);
    expect(inRow('Ali Motors', find.text('Trial: 15 days left')), findsOneWidget);
    expect(auth.claims['u1']!['role'], 'authority');
    expect(find.text('Ali Motors approved: 15-day trial started.'), findsOneWidget);
  });

  testWidgets('a paid plan paid with the request: plan, amount, way and TID; receipt; approve = paid at once',
      (tester) async {
    final plan = (await PlanRepository(store).add(const PlanInput(name: '6 Months', prices: {BillingPeriod.sixMonths: 8000}))).id;
    ask('u1', 'Ali Motors');
    store.docs['trial_requests/u1']!.addAll({
      'planId': plan,
      'planName': '6 Months',
      'amountPkr': 6400,
      'method': 'jazzCash',
      'tid': 'TX-77',
    });
    await pumpOnline(tester);
    expect(inRequest('Ali Motors', find.textContaining('Paid first: 6 Months · Rs 6,400 · JazzCash · TID TX-77')),
        findsOneWidget);
    expect(inRequest('Ali Motors', find.text('Payment OK, approve')), findsOneWidget);
    await tester.tap(inRequest('Ali Motors', find.byKey(const Key('viewRequestReceipt'))));
    await tester.pumpAndSettle();
    expect(find.text('No picture was attached.'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await tapAndWait(tester, inRequest('Ali Motors', find.byKey(const Key('approveRequest'))));
    expect(find.textContaining('Ali Motors approved: 6 Months paid until'), findsOneWidget);
    expect(store.docs.keys.where((k) => k.startsWith('trials/')), isEmpty);
  });

  testWidgets('an approval that cannot go through says why and keeps the request', (tester) async {
    ask('u1', 'Ali Motors', verified: false);
    await pumpOnline(tester);
    await tapAndWait(tester, inRequest('Ali Motors', find.byKey(const Key('approveRequest'))));
    expect(find.text('The owner has not verified the email yet.'), findsOneWidget);
    expect(find.byKey(const Key('request-Ali Motors')), findsOneWidget);
  });

  testWidgets('reject asks for a reason the owner will see', (tester) async {
    ask('u1', 'Ali Motors');
    await pumpOnline(tester);
    await tester.tap(inRequest('Ali Motors', find.byKey(const Key('rejectRequest'))));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('rejectReason')), 'Please call us first');
    await tester.pump();
    await tapAndWait(tester, find.byKey(const Key('confirmReject')));

    expect(find.byKey(const Key('request-Ali Motors')), findsNothing);
    expect(store.docs['trial_requests/u1']!['reason'], 'Please call us first');
  });
  group('payments to check (screen 3 of the app)', () {
    const png1x1 =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';
    late String ws;
    late String planId;

    Future<void> setUpProof(WidgetTester tester, {String? image = png1x1}) async {
      await tester.runAsync(() async {
        planId = (await plans.add(const PlanInput(name: 'Monthly', prices: {BillingPeriod.monthly: 3000}))).id;
        ws = (await subs.startTrial(showroom: 'Ali Motors', email: 'ali@x.pk', pcId: 'PC-1')).id;
      });
      store.docs['payment_proofs/$ws'] = {
        'planId': planId,
        'planName': 'Monthly',
        'amountPkr': 3000,
        'method': 'easyPaisa',
        'tid': 'EP-889911',
        if (image != null) 'image': image,
        'status': 'sent',
        'sentAt': today,
      };
    }

    testWidgets('a waiting payment is listed with View receipt', (tester) async {
      await setUpProof(tester);
      await pumpOnline(tester);
      expect(find.text('Payments to check (1)'), findsOneWidget);
      expect(find.textContaining('EP-889911'), findsWidgets);
      await tester.tap(find.byKey(const Key('viewReceipt')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const Key('receiptImage')), findsOneWidget);
      expect(find.textContaining('EasyPaisa'), findsWidgets);
      expect(find.textContaining('Rs 3,000'), findsWidgets);
    });

    testWidgets('the card says the period, and an upgrade with its credit', (tester) async {
      await setUpProof(tester);
      store.docs['payment_proofs/$ws']!.addAll({'period': 'yearly', 'kind': 'upgrade', 'creditPkr': 750});
      await pumpOnline(tester);
      expect(find.textContaining('Monthly Yearly'), findsNothing);
      expect(find.textContaining('Yearly · Upgrade, credit Rs 750'), findsOneWidget);
    });

    testWidgets('no picture: the receipt says so', (tester) async {
      await setUpProof(tester, image: null);
      await pumpOnline(tester);
      await tester.tap(find.byKey(const Key('viewReceipt')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('No picture was attached.'), findsOneWidget);
    });

    testWidgets('Mark paid accepts it: the showroom is paid, the card goes', (tester) async {
      await setUpProof(tester);
      await pumpOnline(tester);
      await tapAndWait(tester, find.byKey(const Key('acceptPayment')));
      expect(store.docs['payment_proofs/$ws']!['status'], 'paid');
      expect(store.docs['subscriptions/$ws']!['planName'], 'Monthly');
      expect(find.text('Payments to check (1)'), findsNothing);
    });

    testWidgets('Reject asks for the reason the owner sees', (tester) async {
      await setUpProof(tester);
      await pumpOnline(tester);
      await tester.tap(find.byKey(const Key('rejectPayment')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('rejectReason')), 'TID not found');
      await tester.pump();
      await tapAndWait(tester, find.byKey(const Key('confirmReject')));
      expect(store.docs['payment_proofs/$ws']!['status'], 'rejected');
      expect(store.docs['payment_proofs/$ws']!['reason'], 'TID not found');
    });
  });

  test('a paid plan in its 14 days of grace has its own label', () {
    expect(subscriptionLabel(SubscriptionState.grace), 'Grace (renew)');
    expect(subscriptionColor(SubscriptionState.grace), isNot(subscriptionColor(SubscriptionState.active)));
  });
}

// Authored by: Moazzam Samoo
