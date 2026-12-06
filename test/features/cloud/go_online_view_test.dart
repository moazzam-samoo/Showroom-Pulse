import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_account.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_offer.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_totals.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_upload.dart';
import 'package:tahir_showroom/app/features/cloud/domain/payment_proof.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/controllers/go_online_controller.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/controllers/pay_controller.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/views/go_online_view.dart';
import 'package:tahir_showroom/app/features/sync/domain/publisher.dart';

import '../../helpers/pump.dart';
import 'cloud_fakes.dart';

/// Screen 2 on screen: the left stepper and each step's content.
void main() {
  late FakeCloudAuth auth;
  late MemoryTrialRequests requests;
  late CloudAccount account;
  late List<CloudUploadResult> uploads;
  late GoOnlineController c;

  const owner = OwnerDetails(showroom: 'Ali Motors', owner: 'Ali', phone: '0300-1234567', email: 'ali@x.pk');
  const offer = CloudOffer(plans: [
    OfferPlan(id: 'm1', name: 'Monthly', prices: {BillingPeriod.monthly: 3400}),
    OfferPlan(id: 'y1', name: 'Yearly', prices: {BillingPeriod.monthly: 18000}, phones: 3),
  ], trialDays: 15);
  const synced = PublishRun(published: 5, deleted: 0, status: PublishStatus.synced);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    auth = FakeCloudAuth();
    requests = MemoryTrialRequests();
    account = CloudAccount(auth, requests, pcId: 'PC-1', branchId: 'b', clock: () => auth.now);
    uploads = [];
    c = Get.put(GoOnlineController(
      account: account,
      upload: (_) async => uploads.removeAt(0),
      fallbackDetails: const OwnerDetails(showroom: 'Ali Motors', owner: 'Ali', phone: '0300', email: ''),
      pollEvery: null,
      loadOffer: () async => offer,
      makePay: (store, planId, period) => PayController(
        loadOffer: () async => const CloudOffer(plans: [
          OfferPlan(id: 'm1', name: 'Monthly', prices: {BillingPeriod.monthly: 3400}),
          OfferPlan(id: 'y1', name: 'Yearly', prices: {BillingPeriod.monthly: 18000}, phones: 3),
        ], trialDays: 15, accounts: PaymentAccounts(jazzCash: '0300-1112223')),
        store: store,
        workspace: () async => 'request',
        isLifetime: () => false,
        pickImage: () async => null,
        shrink: (b) async => null,
        initialPlanId: planId,
        initialPeriod: period,
      ),
    ));
  });
  tearDown(Get.reset);

  Future<void> pump(WidgetTester tester, {bool dark = false, Size size = const Size(1400, 900)}) async {
    await pumpWidgetInApp(tester, const GoOnlinePanel(), dark: dark, size: size);
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Approved and on the upload step, without the UI.
  Future<void> toUpload(WidgetTester tester) async {
    await tester.runAsync(() async {
      await account.signUp(owner, 'secret123');
      auth.verify();
      await account.requestTrial();
      requests.docs['u1']!
        ..['status'] = 'approved'
        ..['workspace'] = 'ws-1';
      auth.claims = {'ws': 'ws-1', 'branch': 'b', 'role': 'authority', 'device': 'PC-1'};
      await c.refreshStatus();
    });
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('the stepper names the five steps', (tester) async {
    await pump(tester);
    for (final s in ['Account', 'Verify email', 'Plan', 'Upload & check', 'Connected']) {
      expect(find.text(s), findsWidgets);
    }
  });

  testWidgets('Create account: the form signs up and shows where the link went', (tester) async {
    await pump(tester);
    expect(find.byKey(const Key('goOnline.showroom')), findsOneWidget);
    expect(
        tester
            .widget<TextField>(
                find.descendant(of: find.byKey(const Key('goOnline.showroom')), matching: find.byType(TextField)))
            .controller!
            .text,
        'Ali Motors',
        reason: 'filled from the settings');
    await tester.enterText(find.byKey(const Key('goOnline.email')), 'ali@x.pk');
    await tester.enterText(find.byKey(const Key('goOnline.password')), 'secret123');
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('goOnline.createAccount')));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('ali@x.pk'), findsWidgets);
    expect(find.byKey(const Key('goOnline.sendAgain')), findsOneWidget);
  });

  testWidgets('a form problem is shown', (tester) async {
    await pump(tester);
    await tester.enterText(find.byKey(const Key('goOnline.email')), 'ali@x.pk');
    await tester.enterText(find.byKey(const Key('goOnline.password')), 'short');
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('goOnline.createAccount')));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Use a password of at least 8'), findsOneWidget);
  });

  testWidgets('"Sign in instead" asks only for email and password', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('goOnline.toSignIn')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('goOnline.showroom')), findsNothing);
    expect(find.byKey(const Key('goOnline.signIn')), findsOneWidget);
  });

  testWidgets('Cloud turned off with a paid plan: the wizard opens on Sign in with the email filled in',
      (tester) async {
    await tester.runAsync(() async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('cloud_remembered_plan',
          '{"plan":"Max · 6 Months","paidUntil":"2027-06-05","name":"Max","email":"ali@x.pk"}');
      await c.restoreSaved(); // the wizard is opened after Turn off Cloud
      await c.refreshStatus();
    });
    await pump(tester);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.byKey(const Key('goOnline.showroom')), findsNothing);
    expect(find.byKey(const Key('goOnline.signIn')), findsOneWidget);
    expect(find.widgetWithText(TextField, 'ali@x.pk'), findsOneWidget);
    expect(find.textContaining('Max · 6 Months'), findsOneWidget);
  });

  testWidgets('waiting for approval and a rejection with its reason', (tester) async {
    await tester.runAsync(() async {
      await account.signUp(owner, 'secret123');
      auth.verify();
      await account.requestTrial();
      await c.refreshStatus();
    });
    await pump(tester);
    expect(find.textContaining('Waiting for approval'), findsOneWidget);
    requests.docs['u1']!
      ..['status'] = 'rejected'
      ..['reason'] = 'Please call us first';
    await tester.runAsync(c.refreshStatus);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Please call us first'), findsOneWidget);
    expect(find.byKey(const Key('goOnline.requestTrial')), findsOneWidget);
  });

  group('no endless spinners: a Check button instead', () {
    testWidgets('verify email: Check now says plainly that it is not verified yet', (tester) async {
      await tester.runAsync(() async {
        await account.signUp(owner, 'secret123');
        await c.refreshStatus();
      });
      await pump(tester);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('goOnline.checkNow')));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('not verified yet'), findsOneWidget);

      auth.verify();
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('goOnline.checkNow')));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('goOnline.plan.trial')), findsOneWidget);
    });

    testWidgets('waiting for approval: no spinner, a Check now button', (tester) async {
      await tester.runAsync(() async {
        await account.signUp(owner, 'secret123');
        auth.verify();
        await account.requestTrial();
        await c.refreshStatus();
      });
      await pump(tester);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byKey(const Key('goOnline.checkNow')), findsOneWidget);
    });
  });

  testWidgets('a paid plan chosen after a free trial request: waiting names it and offers Pay now, once the plans load',
      (tester) async {
    await tester.runAsync(() async {
      await account.signUp(owner, 'secret123');
      auth.verify();
      await account.requestTrial();
    });
    c.choose('y1');
    c.step.value = GoOnlineStep.waitingApproval;
    await pump(tester);
    await tester.runAsync(c.refreshStatus); // the plans arrive after the page is built
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Yearly plan chosen'), findsOneWidget);
    expect(find.textContaining('Free trial'), findsNothing);
    expect(find.textContaining('To start Yearly now'), findsOneWidget);
    expect(find.byKey(const Key('goOnline.payNow')), findsOneWidget);
  });

  group('a paid plan: pay first, inside the wizard', () {
    Future<void> toPlans(WidgetTester tester) async {
      await tester.runAsync(() async {
        await account.signUp(owner, 'secret123');
        auth.verify();
        await c.refreshStatus();
      });
      await pump(tester);
    }

    testWidgets('Continue to payment shows the Pay form here; Back returns to the plans', (tester) async {
      await toPlans(tester);
      await tester.tap(find.byKey(const Key('goOnline.plan.y1')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Continue to payment'), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('goOnline.requestTrial')));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Pay for Yearly'), findsOneWidget);
      expect(find.byKey(const Key('pay.tid')), findsOneWidget);
      expect(find.text('0300-1112223'), findsOneWidget);

      await tester.tap(find.byKey(const Key('goOnline.backToPlans')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const Key('goOnline.plan.trial')), findsOneWidget);
    });

    testWidgets('after the TID is sent: the payment is being checked', (tester) async {
      await toPlans(tester);
      c.choose('y1');
      await tester.runAsync(() async {
        await c.requestTrial();
        final pay = Get.find<PayController>();
        await pay.load();
        pay.tid.value = 'TX-1';
        await pay.submit();
      });
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const Key('cloud.doneTick')), findsOneWidget);
      expect(find.text('Payment request sent'), findsOneWidget);
      expect(find.textContaining('When we approve it, your Yearly plan starts'), findsOneWidget);
      expect(find.byKey(const Key('goOnline.payNow')), findsNothing);
    });

    testWidgets('waiting on a free trial with a paid plan chosen later: Pay now', (tester) async {
      await tester.runAsync(() async {
        await account.signUp(owner, 'secret123');
        auth.verify();
        await account.requestTrial();
        await c.refreshStatus();
      });
      c.choose('m1');
      await pump(tester);
      expect(find.byKey(const Key('goOnline.payNow')), findsOneWidget);
    });
  });

  testWidgets('after the online copy was deleted: a note, no free trial, a plan is needed', (tester) async {
    await tester.runAsync(() async {
      await account.signUp(owner, 'secret123');
      auth.verify();
      await account.requestTrial();
      requests.docs['u1']!
        ..['status'] = 'closed'
        ..['workspace'] = 'ws-old'
        ..['deletedOn'] = '2026-12-05';
      await c.refreshStatus();
    });
    await pump(tester);
    expect(find.textContaining('online copy was deleted on 5 Dec 2026'), findsOneWidget);
    expect(find.byKey(const Key('goOnline.plan.trial')), findsNothing);
    expect(c.choice.value, 'm1', reason: 'the first plan is chosen for the owner');
    expect(find.text('Continue to payment'), findsOneWidget);
  });

  testWidgets('choose a plan: the free trial first, then the plans; a tap selects one', (tester) async {
    await tester.runAsync(() async {
      await account.signUp(owner, 'secret123');
      auth.verify();
      await c.refreshStatus();
    });
    await pump(tester);
    expect(find.byKey(const Key('goOnline.plan.trial')), findsOneWidget);
    expect(find.byKey(const Key('goOnline.plan.m1')), findsOneWidget);
    expect(find.byKey(const Key('goOnline.plan.y1')), findsOneWidget);
    expect(find.textContaining('15 days free'), findsWidgets);
    expect(find.text('Request free trial'), findsOneWidget);

    await tester.tap(find.byKey(const Key('goOnline.plan.y1')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(c.choice.value, 'y1');
    expect(find.text('Continue to payment'), findsOneWidget);

    await tester.tap(find.byKey(const Key('goOnline.plan.trial')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Request free trial'), findsOneWidget);
  });

  testWidgets('upload: the totals table, Approve only when everything matches', (tester) async {
    await pump(tester);
    await toUpload(tester);
    uploads.add(const CloudUploadResult(synced, [
      TotalsRow('Bikes in stock', 3, 2, money: false),
      TotalsRow('Cash: Personal', 500000, 500000),
    ]));
    await tester.runAsync(c.startUpload);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Bikes in stock'), findsOneWidget);
    expect(find.text('Rs. 5,000'), findsNWidgets(2));
    expect(find.textContaining('do not match'), findsOneWidget);
    final approve = tester.widget<ElevatedButton>(
        find.descendant(of: find.byKey(const Key('goOnline.approve')), matching: find.byType(ElevatedButton)));
    expect(approve.onPressed, isNull);
    expect(find.byKey(const Key('goOnline.retry')), findsOneWidget);
  });

  testWidgets('connected: Pair a phone is shown', (tester) async {
    await pump(tester);
    await toUpload(tester);
    uploads.add(const CloudUploadResult(synced, [TotalsRow('Bikes in stock', 3, 3, money: false)]));
    await tester.runAsync(() async {
      await c.startUpload();
      await c.approveTotals();
    });
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('online'), findsWidgets);
    expect(find.byKey(const Key('goOnline.pairPhone')), findsOneWidget);
    expect(find.byKey(const Key('goOnline.payNow')), findsNothing, reason: 'the free trial needs no payment');
  });

  testWidgets('connected after choosing a paid plan: Pay for it is offered', (tester) async {
    await pump(tester);
    await toUpload(tester);
    c.choose('m1');
    uploads.add(const CloudUploadResult(synced, [TotalsRow('Bikes in stock', 3, 3, money: false)]));
    await tester.runAsync(() async {
      await c.startUpload();
      await c.approveTotals();
    });
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Pay for Monthly'), findsOneWidget);
  });

  testWidgets('offline: a banner says the step may be old', (tester) async {
    await tester.runAsync(() async {
      await account.signUp(owner, 'secret123');
      auth.offline = true;
      await c.refreshStatus();
    });
    await pump(tester);
    expect(find.byKey(const Key('goOnline.offline')), findsOneWidget);
  });

  testWidgets('fits the Cloud area of Settings in the smallest window (about 420 wide): the plans and the step bar',
      (tester) async {
    await tester.runAsync(() async {
      await account.signUp(owner, 'secret123');
      auth.verify();
      await c.refreshStatus();
    });
    await pump(tester, size: const Size(420, 900));
    expect(tester.takeException(), isNull);
    expect(find.text('Step 3 of 5 · Plan'), findsOneWidget);
    expect(find.byKey(const Key('goOnline.plan.y1')), findsOneWidget);
  });

  for (final dark in [false, true]) {
    testWidgets('fits the smallest window (800 wide), ${dark ? 'dark' : 'light'}', (tester) async {
      await pump(tester, dark: dark, size: const Size(800, 600));
      await toUpload(tester);
      uploads.add(const CloudUploadResult(synced, [TotalsRow('Outstanding installments', 13500025, 13500025)]));
      await tester.runAsync(c.startUpload);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    });
  }
}
// Authored by: Moazzam Samoo
