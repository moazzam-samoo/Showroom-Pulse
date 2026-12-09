import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_account.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_totals.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_offer.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_upload.dart';
import 'package:tahir_showroom/app/features/cloud/domain/payment_proof.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/controllers/go_online_controller.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/controllers/upgrade_cloud_controller.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/controllers/pay_controller.dart';
import 'package:tahir_showroom/app/features/sync/domain/publisher.dart';

import 'cloud_fakes.dart';

/// Screen 2, the Go Online wizard (plan §4.6): the controller behind the
/// five steps. The view only shows what it holds.
void main() {
  late FakeCloudAuth auth;
  late MemoryTrialRequests requests;
  late CloudAccount account;
  late List<Object> uploads; // CloudUploadResult or an exception, one per run
  late int holdsReleased;
  late int connectedCalls;
  late GoOnlineController c;

  const owner = OwnerDetails(showroom: 'Ali Motors', owner: 'Ali', phone: '0300-1234567', email: 'ali@x.pk');
  const matching = [
    TotalsRow('Bikes in stock', 3, 3, money: false),
    TotalsRow('Cash: Personal', 500000, 500000, money: true)
  ];
  const synced = PublishRun(published: 12, deleted: 0, status: PublishStatus.synced);

  const offer = CloudOffer(plans: [
    OfferPlan(id: 'm1', name: 'Monthly', prices: {BillingPeriod.monthly: 3400}),
    OfferPlan(id: 'y1', name: 'Yearly', prices: {BillingPeriod.monthly: 18000}, phones: 3),
  ], trialDays: 15);

  GoOnlineController make(
          {OwnerDetails? fallback, Future<int?> Function()? trialDays, Future<CloudOffer> Function()? loadOffer}) =>
      GoOnlineController(
        account: account,
        upload: (onStage) async {
          onStage(UploadStage.uploading);
          final next = uploads.removeAt(0);
          if (next is Exception) throw next;
          onStage(UploadStage.done);
          return next as CloudUploadResult;
        },
        releaseHold: () async => holdsReleased++,
        onConnected: () => connectedCalls++,
        fallbackDetails: fallback,
        loadTrialDays: trialDays,
        loadOffer: loadOffer,
        pollEvery: null,
      );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    auth = FakeCloudAuth();
    requests = MemoryTrialRequests();
    account = CloudAccount(auth, requests, pcId: 'PC-1', branchId: 'branch-main', clock: () => auth.now);
    uploads = [];
    holdsReleased = 0;
    connectedCalls = 0;
    c = make();
  });

  /// The License Manager's Approve.
  void approve() {
    requests.docs['u1']!
      ..['status'] = 'approved'
      ..['workspace'] = 'ws-1';
    auth.claims = {'ws': 'ws-1', 'branch': 'branch-main', 'role': 'authority', 'device': 'PC-1'};
  }

  Future<void> toUploadStep() async {
    await c.signUp(owner, 'secret123');
    auth.verify();
    await c.pollNow();
    await c.requestTrial();
    approve();
    await c.pollNow();
    expect(c.step.value, GoOnlineStep.upload);
  }

  test('a new PC opens on the Account step (stepper item 1)', () async {
    await c.refreshStatus();
    expect(c.step.value, GoOnlineStep.account);
    expect(c.stepperIndex, 0);
  });

  test('sign up moves to Verify email and shows where the link went', () async {
    expect(await c.signUp(owner, 'secret123'), isTrue);
    expect((c.step.value, c.email.value, c.stepperIndex), (GoOnlineStep.verifyEmail, 'ali@x.pk', 1));
    expect(c.error.value, isEmpty);
  });

  test('a bad form shows the problem and stays on Account', () async {
    expect(await c.signUp(owner, 'short'), isFalse);
    expect(c.step.value, GoOnlineStep.account);
    expect(c.error.value, contains('at least 8'));
    expect(c.busy.value, isFalse);
  });

  test('an email that already has an account says to sign in', () async {
    await account.signUp(owner, 'secret123');
    await auth.signOut();
    expect(await c.signUp(owner, 'secret123'), isFalse);
    expect(c.error.value, contains('Sign in'));
  });

  test('the wizard notices the link click by itself (polling)', () async {
    c = make(trialDays: () async => 10);
    await c.signUp(owner, 'secret123');
    await c.pollNow();
    expect(c.step.value, GoOnlineStep.verifyEmail);
    auth.verify();
    await c.pollNow();
    expect((c.step.value, c.stepperIndex), (GoOnlineStep.requestTrial, 2));
    expect(c.trialDays.value, 10, reason: 'the trial length comes from the cloud');
  });

  test('the trial length falls back to 15 days when the cloud cannot say', () async {
    c = make(trialDays: () async => throw Exception('offline'));
    await c.signUp(owner, 'secret123');
    auth.verify();
    await c.pollNow();
    expect(c.trialDays.value, 15);
  });

  test('send again: a new link, at most once a minute', () async {
    await c.signUp(owner, 'secret123');
    await c.sendLinkAgain();
    expect(c.error.value, contains('Wait a minute'));
    auth.now = auth.now.add(const Duration(seconds: 61));
    await c.sendLinkAgain();
    expect((auth.sentLinks, c.error.value), (2, ''));
    expect(c.info.value, contains('ali@x.pk'));
  });

  test('request, wait, approval: the wizard moves on to Upload by itself', () async {
    await toUploadStep();
    expect(c.stepperIndex, 3);
  });

  test('waiting for approval stays on the Free trial item', () async {
    await c.signUp(owner, 'secret123');
    auth.verify();
    await c.pollNow();
    await c.requestTrial();
    expect((c.step.value, c.stepperIndex), (GoOnlineStep.waitingApproval, 2));
    await c.pollNow();
    expect(c.step.value, GoOnlineStep.waitingApproval);
  });

  test('a rejection shows the reason; sending again goes back to waiting', () async {
    await c.signUp(owner, 'secret123');
    auth.verify();
    await c.pollNow();
    await c.requestTrial();
    requests.docs['u1']!
      ..['status'] = 'rejected'
      ..['reason'] = 'Please call us first';
    await c.pollNow();
    expect((c.step.value, c.reason.value), (GoOnlineStep.rejected, 'Please call us first'));
    await c.requestTrial();
    expect(c.step.value, GoOnlineStep.waitingApproval);
  });

  test('signed in on a login that never asked: the request uses the showroom settings', () async {
    await account.signUp(owner, 'secret123');
    auth.verify();
    await account.signOut(); // also forgets the saved details
    c = make(fallback: const OwnerDetails(showroom: 'Ali Motors', owner: 'Ali', phone: '0300', email: ''));
    expect(await c.signIn('ali@x.pk', 'secret123'), isTrue);
    expect(c.step.value, GoOnlineStep.requestTrial);
    await c.requestTrial();
    expect(requests.docs['u1']!['showroom'], 'Ali Motors');
    expect(requests.docs['u1']!['email'], 'ali@x.pk');
    expect(c.step.value, GoOnlineStep.waitingApproval);
  });

  test('a wrong password shows the sign-in message', () async {
    await account.signUp(owner, 'secret123');
    await auth.signOut();
    expect(await c.signIn('ali@x.pk', 'wrong-pass'), isFalse);
    expect(c.error.value, contains('Sign-in failed'));
  });

  test('upload: matching totals let the owner approve, then Connected', () async {
    await toUploadStep();
    uploads.add(const CloudUploadResult(synced, matching));
    await c.startUpload();
    expect(c.uploadResult.value!.allMatch, isTrue);
    expect(c.canApprove, isTrue);
    await c.approveTotals();
    expect((c.step.value, c.stepperIndex), (GoOnlineStep.connected, 4));
    expect(connectedCalls, 1, reason: 'the sync indicator starts at once');
    await c.refreshStatus();
    expect(c.step.value, GoOnlineStep.connected, reason: 'remembered');
  });

  test('turn off then sign in again: goes straight to Connected and fires onConnected once', () async {
    await toUploadStep();
    uploads.add(const CloudUploadResult(synced, matching));
    await c.startUpload();
    await c.approveTotals();
    expect(connectedCalls, 1);

    await account.signOut(keepUploadApproval: true);
    connectedCalls = 0;
    c = make();

    expect(await c.signIn('ali@x.pk', 'secret123'), isTrue);
    expect(c.step.value, GoOnlineStep.connected);
    expect(connectedCalls, 1);

    await c.refreshStatus();
    expect(connectedCalls, 1, reason: 'already connected: does not fire twice');
  });

  test('upload: totals that do not match cannot be approved', () async {
    await toUploadStep();
    uploads.add(const CloudUploadResult(synced, [TotalsRow('Bikes in stock', 3, 2, money: false)]));
    await c.startUpload();
    expect(c.canApprove, isFalse);
    expect(c.uploadError.value, contains('do not match'));
    await c.approveTotals();
    expect(c.step.value, GoOnlineStep.upload);
  });

  test('upload offline: the PC data is unchanged and Retry runs it again', () async {
    await toUploadStep();
    uploads
      ..add(const CloudUploadResult(PublishRun(status: PublishStatus.offline)))
      ..add(const CloudUploadResult(synced, matching));
    await c.startUpload();
    expect(c.uploadError.value, allOf(contains('internet'), contains('unchanged')));
    expect(c.canApprove, isFalse);
    await c.startUpload();
    expect((c.uploadError.value, c.canApprove), ('', true));
  });

  test('the backup before the upload failed: says so, nothing was sent, Retry', () async {
    await toUploadStep();
    uploads.add(const CloudBackupException());
    await c.startUpload();
    expect(c.uploadError.value, allOf(contains('backup'), contains('Nothing was sent')));
    expect(c.canApprove, isFalse);
  });

  test('an upload that fails with an error offers Retry too', () async {
    await toUploadStep();
    uploads.add(Exception('Firestore refused publish (403)'));
    await c.startUpload();
    expect(c.uploadError.value, contains('unchanged'));
    expect((c.uploading.value, c.busy.value), (false, false));
  });

  test('restored data waits for the owner; "Send this data" releases it and uploads', () async {
    await toUploadStep();
    uploads
      ..add(const CloudUploadResult(PublishRun(status: PublishStatus.heldAfterRestore)))
      ..add(const CloudUploadResult(synced, matching));
    await c.startUpload();
    expect(c.heldAfterRestore, isTrue);
    expect(c.uploadError.value, contains('restored'));
    await c.sendRestoredData();
    expect(holdsReleased, 1);
    expect(c.canApprove, isTrue);
  });

  test('every upload status has words for the owner', () {
    for (final s in PublishStatus.values.where((s) => s != PublishStatus.synced)) {
      expect(GoOnlineController.uploadMessage(s), isNotEmpty, reason: '$s');
    }
  });

  test('offline: the last step is kept and the wizard says so', () async {
    await c.signUp(owner, 'secret123');
    auth.offline = true;
    requests.offline = true;
    await c.refreshStatus();
    expect((c.step.value, c.offline.value), (GoOnlineStep.verifyEmail, true));
    auth.offline = false;
    requests.offline = false;
    await c.refreshStatus();
    expect(c.offline.value, isFalse);
  });

  test('another PC\'s login: wrong PC, and "Use another account" starts again', () async {
    await c.signUp(owner, 'secret123');
    auth.verify();
    await c.pollNow();
    await c.requestTrial();
    approve();
    auth.claims = {...auth.claims, 'device': 'PC-2'};
    await c.pollNow();
    expect(c.step.value, GoOnlineStep.wrongPc);
    await c.useAnotherAccount();
    expect(c.step.value, GoOnlineStep.account);
    expect(await CloudAccount.savedWorkspace(), isNull);
  });

  group('plans and Check now (manual test 2026-12-06: no endless spinner; the free trial is one of the plans)', () {
    test('the plan step lists the free trial first, chosen, and the paid plans', () async {
      c = make(loadOffer: () async => offer);
      await c.signUp(owner, 'secret123');
      auth.verify();
      await c.pollNow();
      expect(c.step.value, GoOnlineStep.requestTrial);
      expect(c.offer.value!.plans.map((p) => p.name), ['Monthly', 'Yearly']);
      expect(c.choice.value, GoOnlineController.trialChoice);
      expect(c.chosenPlan, isNull);
    });

    test('signed in straight onto the plan step: the paid plans are read too, not only the trial', () async {
      await account.signUp(owner, 'secret123');
      auth.verify();
      await account.signOut();
      c = make(loadOffer: () async => offer);
      expect(await c.signIn('ali@x.pk', 'secret123'), isTrue);
      expect(c.step.value, GoOnlineStep.requestTrial);
      expect(c.offer.value?.plans.map((p) => p.name), ['Monthly', 'Yearly']);
    });

    test('a paid plan chosen: the request goes the same way, and once connected it is offered to pay', () async {
      c = make(loadOffer: () async => offer);
      await c.signUp(owner, 'secret123');
      auth.verify();
      await c.pollNow();
      c.choose('y1');
      expect(c.chosenPlan!.name, 'Yearly');
      await c.requestTrial();
      expect(c.step.value, GoOnlineStep.waitingApproval);

      // The wizard is closed and opened again: the choice is remembered.
      c = make(loadOffer: () async => offer);
      approve();
      await c.refreshStatus();
      uploads.add(const CloudUploadResult(synced, matching));
      await c.startUpload();
      await c.approveTotals();
      expect(c.step.value, GoOnlineStep.connected);
      expect(c.planToPay?.id, 'y1');
    });

    test('the free trial chosen: nothing to pay when connected', () async {
      c = make(loadOffer: () async => offer);
      await toUploadStep();
      uploads.add(const CloudUploadResult(synced, matching));
      await c.startUpload();
      await c.approveTotals();
      expect(c.planToPay, isNull);
    });

    test('plans cannot be read (offline): the free trial is still offered', () async {
      c = make(loadOffer: () async => throw Exception('offline'));
      await c.signUp(owner, 'secret123');
      auth.verify();
      await c.pollNow();
      expect(c.offer.value, isNull);
      expect(c.choice.value, GoOnlineController.trialChoice);
    });

    test('opened again: the saved step shows at once, before Firebase answers', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(CloudAccount.lastStepKey, GoOnlineStep.waitingApproval.name);
      await prefs.setString(GoOnlineController.chosenPlanKey, 'y1');
      await c.restoreSaved();
      expect((c.step.value, c.choice.value), (GoOnlineStep.waitingApproval, 'y1'));
    });

    test('Check now on Verify email: says so when the link was not clicked yet, moves on when it was', () async {
      await c.signUp(owner, 'secret123');
      await c.checkNow();
      expect(c.step.value, GoOnlineStep.verifyEmail);
      expect(c.info.value, contains('not verified yet'));
      expect(c.checking.value, isFalse);
      auth.verify();
      await c.checkNow();
      expect(c.step.value, GoOnlineStep.requestTrial);
    });

    test('Check now while waiting for approval: not approved yet, then moves on', () async {
      await c.signUp(owner, 'secret123');
      auth.verify();
      await c.pollNow();
      await c.requestTrial();
      await c.checkNow();
      expect(c.info.value, contains('not approved yet'));
      approve();
      await c.checkNow();
      expect(c.step.value, GoOnlineStep.upload);
    });
  });

  group('a paid plan is paid first, inside the wizard', () {
    late GoOnlineController w;
    setUp(() {
      w = GoOnlineController(
        account: account,
        upload: (_) async => uploads.removeAt(0) as CloudUploadResult,
        loadOffer: () async => offer,
        makePay: (store, planId, period) => PayController(
          loadOffer: () async => offer,
          store: store,
          workspace: () async => 'request',
          isLifetime: () => false,
          pickImage: () async => null,
          shrink: (b) async => null,
          initialPlanId: planId,
          initialPeriod: period,
        ),
        pollEvery: null,
      );
    });
    tearDown(Get.reset);

    Future<void> toPlanStep() async {
      await w.signUp(owner, 'secret123');
      auth.verify();
      await w.pollNow();
      await w.refreshStatus();
      expect(w.step.value, GoOnlineStep.requestTrial);
    }

    test('the free trial is asked at once, no payment', () async {
      await toPlanStep();
      await w.requestTrial();
      expect(w.paying.value, isFalse);
      expect(w.step.value, GoOnlineStep.waitingApproval);
    });

    test('Continue with a plan opens the payment; nothing is sent before the TID', () async {
      await toPlanStep();
      w.choose('y1');
      await w.requestTrial();
      expect(w.paying.value, isTrue);
      expect(requests.docs, isEmpty, reason: 'pay first');
      final pay = Get.find<PayController>();
      await pay.load();
      expect(pay.plan.value?.id, 'y1');
    });

    test('sending the TID sends the request with the payment and waits for the check', () async {
      await toPlanStep();
      w.choose('y1');
      await w.requestTrial();
      final pay = Get.find<PayController>();
      await pay.load();
      pay
        ..chooseMethod(PayMethod.easyPaisa)
        ..tid.value = 'EP-9';
      await pay.submit();
      expect(pay.error.value, '');
      expect(requests.docs['u1']!['tid'], 'EP-9');
      expect(requests.docs['u1']!['planId'], 'y1');
      expect((w.step.value, w.paying.value, w.paidPlan.value), (GoOnlineStep.waitingApproval, false, 'Yearly'));
    });

    test('the period chosen on the plan step is paid for and sent with the request', () async {
      const cats = CloudOffer(plans: [
        OfferPlan(id: 'pro', name: 'Pro', rank: 2, prices: {BillingPeriod.monthly: 3000, BillingPeriod.yearly: 28000}),
      ]);
      w = GoOnlineController(
        account: account,
        upload: (_) async => uploads.removeAt(0) as CloudUploadResult,
        loadOffer: () async => cats,
        makePay: (store, planId, period) => PayController(
          loadOffer: () async => cats,
          store: store,
          workspace: () async => 'request',
          isLifetime: () => false,
          pickImage: () async => null,
          shrink: (b) async => null,
          initialPlanId: planId,
          initialPeriod: period,
        ),
        pollEvery: null,
      );
      await toPlanStep();
      await w.choosePeriod(BillingPeriod.yearly);
      w.choose('pro');
      await w.requestTrial();
      final pay = Get.find<PayController>();
      await pay.load();
      expect((pay.period.value, pay.amount), (BillingPeriod.yearly, 28000));
      pay
        ..chooseMethod(PayMethod.bank)
        ..tid.value = 'B-1';
      await pay.submit();
      expect((requests.docs['u1']!['period'], requests.docs['u1']!['amountPkr']), ('yearly', 28000));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(UpgradeCloudController.chosenPeriodKey), 'yearly');
    });

    test('back from the payment: the plan step again, nothing sent', () async {
      await toPlanStep();
      w.choose('m1');
      await w.requestTrial();
      w.cancelPayment();
      expect(w.paying.value, isFalse);
      expect(requests.docs, isEmpty);
    });

    test('waiting on a free trial request, the owner may still choose and pay a plan', () async {
      await toPlanStep();
      await w.requestTrial();
      w.choose('m1');
      w.startPayment();
      expect(w.paying.value, isTrue);
    });

    test('paid with the request: once connected there is nothing left to pay', () async {
      await toPlanStep();
      w.choose('y1');
      await w.requestTrial();
      final pay = Get.find<PayController>();
      await pay.load();
      pay
        ..chooseMethod(PayMethod.jazzCash)
        ..tid.value = 'TX';
      await pay.submit();
      approve();
      uploads.add(const CloudUploadResult(synced, matching));
      await w.refreshStatus();
      await w.startUpload();
      await w.approveTotals();
      expect(w.step.value, GoOnlineStep.connected);
      expect(w.planToPay, isNull);
    });
  });
}
// Authored by: Moazzam Samoo
