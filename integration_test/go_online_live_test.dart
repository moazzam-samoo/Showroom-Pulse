import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:isar_community/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:showroom_firestore/showroom_firestore.dart';
import 'package:tahir_showroom/app/core/services/file_service.dart';
import 'package:tahir_showroom/app/core/services/isar_service.dart';
import 'package:tahir_showroom/app/core/theme/app_theme.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/customer.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/sync_key.dart';
import 'package:tahir_showroom/app/features/cloud/data/cloud_connection.dart';
import 'package:tahir_showroom/app/features/cloud/data/firebase_cloud.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_account.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_export.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_offer.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_status_service.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_subscription.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_sync_service.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_upload.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/controllers/cloud_subscription_controller.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/controllers/upgrade_cloud_controller.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/widgets/cloud_subscription_panel.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/widgets/sync_indicator.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/widgets/upgrade_cloud_card.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/controllers/go_online_controller.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/views/go_online_view.dart';
import 'package:tahir_showroom/app/features/cloud/domain/payment_proof.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/controllers/pay_controller.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/views/pay_view.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/widgets/release_restore_dialog.dart';
import 'package:tahir_showroom/app/features/cloud/domain/phone_pairing.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/controllers/pair_phone_controller.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/views/pair_phone_view.dart';
import 'package:image/image.dart' as img;
import 'dart:math';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';
import 'package:tahir_showroom/app/features/sync/domain/cloud_records.dart';
import 'package:tahir_showroom/app/features/sync/domain/publisher.dart';
import 'package:tahir_showroom/firebase_options.dart';

/// Go Online on the real Firebase project, from the Windows build, with a
/// dummy owner. The developer's side runs in between with
/// tools/license_admin/tool/go_online_sim.dart (verify, ask, approve,
/// cleanup); this test waits for each of those steps.
///
///   flutter test integration_test/go_online_live_test.dart -d windows
///     --dart-define=EMAIL=sim-<random>@example.com --dart-define=PHASE=closed
///
/// PHASE=closed: the new security rules are not published yet; checks that
/// Firebase Auth, claims and the approval work and that the rules keep the
/// login out of everything else.
///
/// PHASE=open: the rules in firebase/firestore.rules are published; the
/// whole flow (ask, reject, ask again, approve, upload with the totals
/// check, a later change) and what the rules must refuse, with real tokens.
///
/// PHASE=wizard: screen 2 (the Go Online wizard) on screen, driven by taps:
/// create account, the link click noticed by polling, request, rejection
/// with its reason, send again, approval, upload, totals, Approve.
///
/// PHASE=upgrade: screen 1 and the sync indicator: the Upgrade card reads
/// the plans before any sign-in; once online, the sync service publishes
/// with the real Publisher and the indicator shows Synced, then Needs
/// attention after a sign-out.
///
/// PHASE=subscription: screen 5 and the banner on the real subscription:
/// trial, Export data, the trial ending unpaid (the rules stop the sync),
/// Mark paid (sync again), Turn off Cloud.
///
/// PHASE=categories: plan categories (Basic, Pro, Max): a paid Basic,
/// Your plan with only higher categories and their credit, an upgrade proof
/// for Pro accepted by the License Manager (Pro from today, worth the full
/// price), and the plan remembered by Turn off Cloud.
///
/// PHASE=payment: screen 3 (Pay / Renew) after the trial ends unpaid: the
/// proof with a TID and a real picture, what the rules refuse, the License
/// Manager's Reject (reason shown), sent again, accepted (plan active).
///
/// PHASE=restore: the release dialog after a backup restore: nothing goes
/// online while held (Not now), the sync icon asks again, Send makes the
/// online copy the same as the PC (a bike gone from the PC is gone online).
///
/// PHASE=change: publish on each change: a price edit and a new bike reach
/// the online copy by themselves a few seconds later (no sync tapped).
///
/// PHASE=pair: screen 4 with a simulated phone (an anonymous login over
/// REST): nothing readable before pairing, a stranger denied, the owner's
/// phone allowed (reads the records, cannot write), the plan's phone limit,
/// Revoke, and what the rules refuse. Needs Anonymous sign-in turned on.
///
/// Uses in-memory settings and a database in a temp folder, so the real
/// app's settings and data on this PC are never touched. No email is sent
/// (the dummy address is never sent a link).
const email = String.fromEnvironment('EMAIL');
const phase = String.fromEnvironment('PHASE', defaultValue: 'closed');
const password = 'Sim-pass-123';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    }
  });

  /// Polls [check] until it is true (the developer's tool acts meanwhile).
  Future<void> waitFor(String what, Future<bool> Function() check) async {
    // ignore: avoid_print
    print('SIM_WAIT=$what');
    final end = DateTime.now().add(const Duration(minutes: 6));
    while (DateTime.now().isBefore(end)) {
      if (await check()) return;
      await Future<void>.delayed(const Duration(seconds: 3));
    }
    fail('Timed out waiting for: $what');
  }

  test('Go Online with the rules not published yet', () async {
    expect(email, startsWith('sim-'), reason: 'pass --dart-define=EMAIL=sim-…@example.com');
    final auth = FirebaseCloudAuth();
    if (auth.currentUser != null) await auth.signOut();

    // 1. Sign up through the plugin (CloudAccount.signUp would also send the
    //    link; the dummy address must get no mail).
    final user = await auth.signUp(email, password);
    // ignore: avoid_print
    print('SIM_UID=${user.uid}');
    expect(user.emailVerified, isFalse);
    final pcId = 'SIM-PC-${user.uid.substring(0, 6).toUpperCase()}';
    final account = CloudAccount(auth, CloudConnection.trialRequests(), pcId: pcId, branchId: 'sim-branch');
    expect((await account.status()).step, GoOnlineStep.verifyEmail);

    // 2. The owner clicks the link (tool: verify).
    await waitFor('verify', () async => (await auth.reload())?.emailVerified ?? false);

    // 3. The rules are closed: reading or writing the request is refused,
    //    and the owner gets a plain message.
    await expectLater(account.status(),
        throwsA(isA<CloudAccountException>().having((e) => e.message, 'message', contains('online service'))));
    await expectLater(
        account.requestTrial(
            details: const OwnerDetails(showroom: 'Sim Motors', owner: 'Sim', phone: '0300', email: email)),
        throwsA(isA<CloudAccountException>().having((e) => e.message, 'message', contains('online service'))));

    // 4. The developer approves (tool: ask, approve); the claims reach the
    //    app with a token refresh.
    late Map<String, dynamic> claims;
    await waitFor('approve', () async {
      claims = await auth.tokenClaims(refresh: true);
      return claims['ws'] is String;
    });
    expect(claims['ws'], matches(RegExp(r'^ws-[a-z0-9]{6,}$')));
    expect((claims['branch'], claims['role'], claims['device']), ('sim-branch', 'authority', pcId));
    expect(claims['email_verified'], isTrue);

    // 5. Firestore accepts the owner's token (403 = known user, rules say
    //    no; 401 would mean the token itself was refused).
    await expectLater(CloudConnection.store().changeSeq(claims['ws'] as String),
        throwsA(isA<FirestoreException>().having((e) => e.status, 'status', 403)));

    // 6. Errors in plain words, live.
    await expectLater(auth.signUp(email, password),
        throwsA(isA<CloudAuthError>().having((e) => e.kind, 'kind', CloudAuthErrorKind.emailInUse)));
    await expectLater(account.signIn(email, 'wrong-pass-1'),
        throwsA(isA<CloudAccountException>()
            .having((e) => e.message, 'message', 'Sign-in failed. Check the email and password.')));

    await account.signOut();
    expect(auth.currentUser, isNull);
    // ignore: avoid_print
    print('SIM_DONE');
  }, timeout: const Timeout(Duration(minutes: 20)), skip: phase != 'closed');

  test('Go Online end to end with the published rules', () async {
    expect(email, startsWith('sim-'), reason: 'pass --dart-define=EMAIL=sim-…@example.com');
    final auth = FirebaseCloudAuth();
    if (auth.currentUser != null) await auth.signOut();
    final user = await auth.signUp(email, password);
    // ignore: avoid_print
    print('SIM_UID=${user.uid}');
    final uid = user.uid;
    final pcId = 'SIM-PC-${uid.substring(0, 6).toUpperCase()}';
    const branch = 'sim-branch';
    final account = CloudAccount(auth, CloudConnection.trialRequests(), pcId: pcId, branchId: branch);
    const details = OwnerDetails(showroom: 'Sim Motors', owner: 'Sim Owner', phone: '0300-0000000', email: email);
    final raw = _Raw(CloudConnection.projectId);

    // 1. Email verification by link.
    expect((await account.status()).step, GoOnlineStep.verifyEmail);
    expect(await raw.write('trial_requests/$uid', _request(email), serverTime: ['createdAt']), 403,
        reason: 'not verified yet: the request is refused');
    await waitFor('verify', () async => (await auth.reload())?.emailVerified ?? false);
    expect((await account.status()).step, GoOnlineStep.requestTrial);

    // 2. What the rules refuse on the request.
    await auth.tokenClaims(refresh: true); // email_verified in the token
    expect(await raw.write('trial_requests/$uid', _request(email, status: 'approved'), serverTime: ['createdAt']), 403);
    expect(await raw.write('trial_requests/$uid', {..._request(email), 'workspace': 'ws-mine0001'}, serverTime: ['createdAt']), 403);
    expect(await raw.write('trial_requests/$uid', _request('other@example.com'), serverTime: ['createdAt']), 403);
    expect(await raw.write('trial_requests/someone-else', _request(email), serverTime: ['createdAt']), 403);

    // 3. Ask; a paid plan without its TID is refused.
    await account.requestTrial(details: details);
    expect((await account.status()).step, GoOnlineStep.waitingApproval);
    expect(
        await raw.write('trial_requests/$uid', {..._request(email), 'planId': 'p1', 'amountPkr': 100, 'tid': ''},
            serverTime: ['createdAt']),
        403,
        reason: 'paid first: no TID, no request');

    // 4. Rejected with a reason, asked again.
    await waitFor('reject', () async => (await account.status()).step == GoOnlineStep.rejected);
    expect((await account.status()).reason, 'Sim: please call us first');
    await account.requestTrial(details: details);
    expect((await account.status()).step, GoOnlineStep.waitingApproval);

    // 5. Approved: the workspace comes with the claims.
    await waitFor('approve', () async => (await account.status()).step == GoOnlineStep.upload);
    final ws = (await CloudAccount.savedWorkspace())!;
    expect(ws, matches(RegExp(r'^ws-[a-z0-9]{6,}$')));
    expect(await raw.read('subscriptions/$ws'), 200, reason: 'the owner sees its subscription');
    expect(await raw.write('subscriptions/$ws', {'paidUntil': '2030-01-01'}), 403);
    expect(await raw.read('subscriptions/ws-zzzzzzzz'), 403);
    expect(await raw.read('workspaces/ws-zzzzzzzz'), 403);
    expect(await raw.read('plans/none'), anyOf(200, 404), reason: 'plans are readable when signed in');
    expect(await raw.read('licenses/$pcId'), anyOf(200, 404), reason: 'licenses unchanged');
    expect(await raw.read('trials/pc_$pcId'), 403);

    // 6. Upload & check on a test database (450 bikes: more than one chunk).
    SyncKeys.branchId = branch;
    final dir = await Directory.systemTemp.createTemp('go_online_sim_');
    Get.put<FileService>(await FileService().initWithRoot(dir.path));
    final isar = (Get.put<IsarService>(await IsarService().init())).isar;
    final invest = InvestmentService();
    await invest.addCapitalInvestment(amount: 9000000, date: DateTime(2026, 1, 1));
    await isar.writeTxn(() async {
      for (var i = 0; i < 450; i++) {
        await isar.bikes.put(Bike()
          ..engineNumber = 'SIM-E$i'
          ..chassisNumber = 'SIM-C$i'
          ..model = 'Honda'
          ..brand = 'CG125'
          ..color = 'Red'
          ..modelYear = 2025
          ..purchasePrice = 100000
          ..cashSalePrice = 150000
          ..fundedByPersonal = i < 50 ? 100000 : 0
          ..status = i < 5 ? BikeStatusEnum.installment : BikeStatusEnum.available);
      }
      final c = Customer()
        ..fullName = 'Sim Customer'
        ..cnicNumber = '00000-0000000-0'
        ..phoneNumber = '0300';
      await isar.customers.put(c);
      final first = DateTime(2026, 2, 10);
      await isar.installmentContracts.put(InstallmentContract()
        ..bikeId = 1
        ..customerId = c.id
        ..cashPrice = 150000
        ..totalMarkupAmount = 20000
        ..totalAmount = 170000.50
        ..downPayment = 20000
        ..months = 10
        ..monthlyEMI = 15000
        ..contractDate = DateTime(2026, 1, 10)
        ..firstDueDate = first
        ..nextDueDate = first
        ..dayOfMonth = 10
        ..totalPaid = 35000.25
        ..status = ContractStatusEnum.active);
    });
    final store = CloudConnection.store();
    final result = await CloudUpload(isar, invest, store, workspace: ws).run();
    for (final r in result.rows) {
      // ignore: avoid_print
      print('SIM_TOTAL ${r.label}: PC ${r.pc} cloud ${r.cloud} ${r.matches ? 'ok' : 'DIFFERENT'}');
    }
    expect(result.run.status, PublishStatus.synced);
    expect(result.run.published, greaterThan(450));
    expect(result.allMatch, isTrue);

    // 7. A later change sends only that record.
    final bike = (await isar.bikes.filter().engineNumberEqualTo('SIM-E9').findFirst())!;
    await isar.writeTxn(() => isar.bikes.put(bike..cashSalePrice = 155000));
    final again = await Publisher(isar, store, workspace: ws).run();
    expect((again.status, again.published), (PublishStatus.synced, 1));

    // 8. What the rules refuse on the sync data.
    expect(await raw.write('workspaces/$ws/records/bike_fake', {'branchId': 'other-branch', 'seq': 1}), 403);
    expect(await raw.write('workspaces/$ws', {'changeSeq': 1}), 403, reason: 'changeSeq never goes down');
    expect(await raw.write('workspaces/ws-zzzzzzzz/records/bike_x', {'branchId': branch}), 403);

    await account.markUploadApproved();
    expect((await account.status()).step, GoOnlineStep.connected);
    await isar.close(deleteFromDisk: true);
    await account.signOut();
    // ignore: avoid_print
    print('SIM_DONE');
  }, timeout: const Timeout(Duration(minutes: 30)), skip: phase != 'open');

  test('Pay first: a paid plan paid with the request, approved, active at once', () async {
    expect(email, startsWith('sim-'), reason: 'pass --dart-define=EMAIL=sim-…@example.com');
    final auth = FirebaseCloudAuth();
    if (auth.currentUser != null) await auth.signOut();
    final user = await auth.signUp(email, password);
    // ignore: avoid_print
    print('SIM_UID=${user.uid}');
    final uid = user.uid;
    final pcId = 'SIM-PC-${uid.substring(0, 6).toUpperCase()}';
    final account = CloudAccount(auth, CloudConnection.trialRequests(), pcId: pcId, branchId: 'sim-branch');
    const details = OwnerDetails(showroom: 'Sim Motors', owner: 'Sim Owner', phone: '0300-0000000', email: email);
    final raw = _Raw(CloudConnection.projectId);
    await waitFor('verify', () async => (await auth.reload())?.emailVerified ?? false);
    await auth.tokenClaims(refresh: true);

    // 1. What the rules refuse: a paid plan without a TID, a huge picture.
    expect(
        await raw.write('trial_requests/$uid', {..._request(email), 'planId': 'p1', 'amountPkr': 100, 'tid': ''},
            serverTime: ['createdAt']),
        403);
    expect(
        await raw.write('trial_requests/$uid',
            {..._request(email), 'planId': 'p1', 'amountPkr': 100, 'tid': 'T', 'image': 'A' * 300001},
            serverTime: ['createdAt']),
        403);

    // 2. Asked as a free trial first; then the owner chooses a paid plan and
    //    pays in the wizard: the payment is added to the waiting request.
    await account.requestTrial(details: details);
    final offer = await CloudOffer.load(FirestorePlanSource());
    expect(offer.plans, isNotEmpty, reason: 'the License Manager has plans');
    final plan = offer.plans.first;
    final w = GoOnlineController(
      account: account,
      upload: (_) async => throw StateError('no upload in this phase'),
      loadOffer: () async => offer,
      makePay: (store, id, period) => PayController(
        loadOffer: () async => offer,
        store: store,
        workspace: () async => 'request',
        isLifetime: () => false,
        pickImage: () async => null,
        shrink: (b) async => null,
        initialPlanId: id,
        initialPeriod: period,
      ),
      pollEvery: null,
    );
    await w.refreshStatus();
    expect(w.step.value, GoOnlineStep.waitingApproval);
    final period = plan.periods.contains(BillingPeriod.yearly) ? BillingPeriod.yearly : plan.periods.first;
    await w.choosePeriod(period);
    w.choose(plan.id);
    w.startPayment();
    final pay = Get.find<PayController>();
    await pay.load();
    expect((pay.plan.value?.id, pay.period.value), (plan.id, period));
    final picture = img.encodeJpg(img.Image(width: 40, height: 30), quality: 70);
    pay
      ..chooseMethod(PayMethod.jazzCash)
      ..tid.value = 'SIM-TX-1'
      ..image.value = picture;
    await pay.submit();
    expect(pay.error.value, '');
    expect((w.step.value, w.paidPlan.value), (GoOnlineStep.waitingApproval, plan.name));
    expect(await raw.write('trial_requests/$uid', _request(email, status: 'approved'), serverTime: ['createdAt']), 403,
        reason: 'the owner cannot approve itself');

    // 3. The developer checks the payment and approves (tool: approve): the
    //    plan is paid from today, no free trial used.
    await waitFor('approve', () async => (await account.status()).step == GoOnlineStep.upload);
    final ws = (await CloudAccount.savedWorkspace())!;
    final sub = (await CloudConnection.subscriptionReader()(ws))!;
    // ignore: avoid_print
    print('SIM_PAYFIRST ${sub['planName']} ${sub['period']} until ${sub['paidUntil']}, '
        'Rs ${sub['pricePaidPkr']}, phones ${sub['phones']}, branches ${sub['branches']}, staff ${sub['staff']}');
    expect((sub['planName'], sub['period']), (plan.name, period.name));
    expect(sub['pricePaidPkr'], plan.priceOf(period));
    expect(sub['paidUntil'], isNotNull);
    expect(await raw.read('trials/pc_$pcId'), 403);

    await account.signOut();
    Get.reset();
    // ignore: avoid_print
    print('SIM_DONE');
  }, timeout: const Timeout(Duration(minutes: 20)), skip: phase != 'payfirst');

  testWidgets('Go Online wizard on screen (screen 2)', (tester) async {
    expect(email, startsWith('sim-'), reason: 'pass --dart-define=EMAIL=sim-…@example.com');
    final auth = _NoMailAuth(FirebaseCloudAuth());
    if (auth.currentUser != null) await auth.signOut();
    final pcId = 'SIM-PC-${email.substring(4, email.indexOf('@')).toUpperCase()}';
    const branch = 'sim-branch';

    // A small showroom on a test database.
    SyncKeys.branchId = branch;
    final dir = await Directory.systemTemp.createTemp('go_online_wizard_');
    Get.put<FileService>(await FileService().initWithRoot(dir.path));
    final isar = (Get.put<IsarService>(await IsarService().init())).isar;
    final invest = InvestmentService();
    await invest.addCapitalInvestment(amount: 2500000, date: DateTime(2026, 1, 1));
    await isar.writeTxn(() async {
      for (var i = 0; i < 20; i++) {
        await isar.bikes.put(Bike()
          ..engineNumber = 'WIZ-E$i'
          ..chassisNumber = 'WIZ-C$i'
          ..model = 'Honda'
          ..brand = 'CD70'
          ..color = 'Black'
          ..modelYear = 2025
          ..purchasePrice = 120000
          ..cashSalePrice = 160000
          ..fundedByPersonal = i < 10 ? 120000 : 0
          ..status = BikeStatusEnum.available);
      }
    });

    final account = CloudAccount(auth, CloudConnection.trialRequests(), pcId: pcId, branchId: branch);
    final c = Get.put(GoOnlineController(
      account: account,
      upload: (onStage) async => CloudUpload(isar, invest, CloudConnection.store(),
              workspace: (await CloudAccount.savedWorkspace())!)
          .run(onStage: onStage),
      fallbackDetails: const OwnerDetails(showroom: 'Sim Motors', owner: 'Sim Owner', phone: '0300-0000000', email: ''),
      loadTrialDays: cloudTrialDays,
      pollEvery: const Duration(seconds: 3),
    ));
    await tester.pumpWidget(GetMaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const Scaffold(body: SingleChildScrollView(padding: EdgeInsets.all(24), child: GoOnlinePanel())),
    ));

    /// Pumps until [f] is on screen; a problem shown by the wizard fails at once.
    Future<void> until(Finder f, {String? step}) async {
      if (step != null) {
        // ignore: avoid_print
        print('SIM_WAIT=$step');
      }
      final end = DateTime.now().add(const Duration(minutes: 6));
      while (DateTime.now().isBefore(end)) {
        await tester.pump();
        if (f.evaluate().isNotEmpty) return;
        if (c.error.value.isNotEmpty) fail('The wizard showed: ${c.error.value}');
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
      fail('Timed out waiting for $f');
    }

    Future<void> tap(String key) async {
      await tester.tap(find.byKey(Key('goOnline.$key')));
      await tester.pump();
    }

    // 1. Account: the showroom fields come from the settings.
    await until(find.byKey(const Key('goOnline.email')));
    expect(find.text('Sim Motors'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('goOnline.email')), email);
    await tester.enterText(find.byKey(const Key('goOnline.password')), password);
    await tap('createAccount');
    await until(find.byKey(const Key('goOnline.sendAgain')));
    // ignore: avoid_print
    print('SIM_UID=${auth.currentUser!.uid}');
    expect(find.textContaining(email), findsWidgets);
    expect(auth.linksAsked, 1, reason: 'sign up asks for the link (not sent to the dummy address)');

    // 2. Verify: the wizard notices the click by itself.
    await until(find.byKey(const Key('goOnline.requestTrial')), step: 'verify');
    await until(find.textContaining('${c.trialDays.value} days free'));
    // ignore: avoid_print
    print('SIM_TRIAL_DAYS=${c.trialDays.value}');

    // 3. Free trial: request, rejection with its reason, send again.
    await tap('requestTrial');
    await until(find.textContaining('Waiting for approval'));
    await until(find.textContaining('Sim: please call us first'), step: 'reject');
    await tap('requestTrial');
    await until(find.textContaining('Waiting for approval'));

    // 4. Approved: upload and the totals check.
    await until(find.byKey(const Key('goOnline.startUpload')), step: 'approve');
    await tap('startUpload');
    await until(find.byKey(const Key('goOnline.approve')));
    for (final r in c.uploadResult.value!.rows) {
      // ignore: avoid_print
      print('SIM_TOTAL ${r.label}: PC ${r.pc} cloud ${r.cloud} ${r.matches ? 'ok' : 'DIFFERENT'}');
    }
    expect(c.uploadError.value, isEmpty);
    expect(c.canApprove, isTrue);
    expect(find.text('Bikes in stock'), findsOneWidget);

    // 5. Approve: connected, and remembered.
    await tap('approve');
    await until(find.text('Your showroom is online'));
    expect(find.byKey(const Key('goOnline.pairPhone')), findsOneWidget);
    expect((await account.status()).step, GoOnlineStep.connected);

    await isar.close(deleteFromDisk: true);
    await account.signOut();
    // ignore: avoid_print
    print('SIM_DONE');
  }, timeout: const Timeout(Duration(minutes: 30)), skip: phase != 'wizard');
  testWidgets('Upgrade card and sync indicator (screen 1)', (tester) async {
    expect(email, startsWith('sim-'), reason: 'pass --dart-define=EMAIL=sim-…@example.com');
    final auth = _NoMailAuth(FirebaseCloudAuth());
    if (auth.currentUser != null) await auth.signOut();

    // 1. Signed out: the card reads the plans and the trial from the cloud.
    final source = FirestorePlanSource();
    final offer = await CloudOffer.load(source);
    for (final p in offer.plans) {
      // ignore: avoid_print
      print('SIM_PLAN ${p.name}: ${[for (final per in p.periods) '${per.label} Rs ${p.priceOf(per)} '
          '(Lifetime Rs ${offer.priceFor(p, per, lifetime: true)})'].join(', ')}; ${p.features.join(', ')}');
    }
    // ignore: avoid_print
    print('SIM_TRIAL_DAYS=${offer.trialDays} SIM_LIFETIME_OFF=${offer.lifetimeDiscountPercent}%');
    var opened = 0;
    final card = Get.put(UpgradeCloudController(source: source, isLifetime: () => true, onGoOnline: () => opened++));
    Widget app(Widget child) => GetMaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          home: Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(24), child: child)),
        );
    await tester.pumpWidget(app(const UpgradeCloudCard()));
    await card.load();
    await tester.pump();
    expect(card.offline.value, isFalse, reason: 'plans must be readable without signing in');
    expect(find.textContaining('${offer.trialDays} days free'), findsOneWidget);
    expect(card.stage.value, CloudStage.notStarted);
    await tester.tap(find.byKey(const Key('cloud.goOnline')));
    expect(opened, 1);

    // 2. Online (request, approval, first upload approved) on a test database.
    final user = await auth.signUp(email, password);
    // ignore: avoid_print
    print('SIM_UID=${user.uid}');
    final pcId = 'SIM-PC-${email.substring(4, email.indexOf('@')).toUpperCase()}';
    const branch = 'sim-branch';
    final account = CloudAccount(auth, CloudConnection.trialRequests(), pcId: pcId, branchId: branch);
    await waitFor('verify', () async => (await auth.reload())?.emailVerified ?? false);
    await account.requestTrial(
        details: const OwnerDetails(showroom: 'Sim Motors', owner: 'Sim Owner', phone: '0300-0000000', email: email));
    await waitFor('approve', () async => (await account.status()).step == GoOnlineStep.upload);
    final ws = (await CloudAccount.savedWorkspace())!;

    SyncKeys.branchId = branch;
    final dir = await Directory.systemTemp.createTemp('go_online_upgrade_');
    Get.put<FileService>(await FileService().initWithRoot(dir.path));
    final isar = (Get.put<IsarService>(await IsarService().init())).isar;
    await isar.writeTxn(() async {
      for (var i = 0; i < 5; i++) {
        await isar.bikes.put(Bike()
          ..engineNumber = 'UPG-E$i'
          ..chassisNumber = 'UPG-C$i'
          ..model = 'Suzuki'
          ..brand = 'GS150'
          ..color = 'Blue'
          ..modelYear = 2025
          ..purchasePrice = 200000
          ..cashSalePrice = 260000
          ..status = BikeStatusEnum.available);
      }
    });
    final store = CloudConnection.store();
    var lastRun = const PublishRun(status: PublishStatus.offline);
    final sync = Get.put(CloudSyncService(
        publish: (w) async => lastRun = await Publisher(isar, store, workspace: w).run(), every: null));

    // Not approved by the owner yet: no indicator, nothing sent.
    await sync.syncNow();
    expect(sync.state.value, SyncIndicatorState.hidden);
    await account.markUploadApproved();
    expect(await store.changeSeq(ws), 0);

    // 3. Online: the indicator syncs and says so; the card shows it.
    await tester.pumpWidget(app(const Column(children: [UpgradeCloudCard(), SyncIndicator(expanded: true)])));
    await card.load();
    await sync.syncNow();
    await tester.pump();
    // ignore: avoid_print
    print('SIM_SYNC first: ${sync.state.value.name}, ${lastRun.published} records, "${sync.message.value}"');
    expect(sync.state.value, SyncIndicatorState.synced);
    expect(lastRun.published, 5);
    expect(find.text('Your showroom is online'), findsOneWidget);
    expect(find.text('Synced'), findsWidgets);

    // A tap on the indicator syncs again (nothing changed: nothing sent).
    await tester.tap(find.byKey(const Key('cloud.syncIndicator')).last);
    await tester.pump();
    await sync.syncNow(); // joins the run the tap started
    // ignore: avoid_print
    print('SIM_SYNC tap: ${sync.state.value.name}, ${lastRun.published} records');
    expect((sync.state.value, lastRun.published), (SyncIndicatorState.synced, 0));

    // 4. A change: only that record goes.
    final bike = (await isar.bikes.filter().engineNumberEqualTo('UPG-E2').findFirst())!;
    await isar.writeTxn(() => isar.bikes.put(bike..cashSalePrice = 265000));
    await sync.syncNow();
    // ignore: avoid_print
    print('SIM_SYNC change: ${sync.state.value.name}, ${lastRun.published} record');
    expect((sync.state.value, lastRun.published), (SyncIndicatorState.synced, 1));

    // 5. Signed out: needs attention, in plain words.
    await FirebaseAuth.instance.signOut();
    await sync.syncNow();
    await tester.pump();
    // ignore: avoid_print
    print('SIM_SYNC signed out: ${sync.state.value.name}, "${sync.message.value}"');
    expect(sync.state.value, SyncIndicatorState.needsAttention);
    expect(find.text('Needs attention'), findsWidgets);
    expect(sync.message.value, contains('Sign in'));

    await isar.close(deleteFromDisk: true);
    await account.signOut();
    // ignore: avoid_print
    print('SIM_DONE');
  }, timeout: const Timeout(Duration(minutes: 30)), skip: phase != 'upgrade');
  testWidgets('Cloud & Subscription, banner, trial end and payment (screen 5)', (tester) async {
    expect(email, startsWith('sim-'), reason: 'pass --dart-define=EMAIL=sim-…@example.com');
    final auth = _NoMailAuth(FirebaseCloudAuth());
    if (auth.currentUser != null) await auth.signOut();

    // 1. Online: request, approval, first upload approved (test database).
    final user = await auth.signUp(email, password);
    // ignore: avoid_print
    print('SIM_UID=${user.uid}');
    final pcId = 'SIM-PC-${email.substring(4, email.indexOf('@')).toUpperCase()}';
    const branch = 'sim-branch';
    final account = CloudAccount(auth, CloudConnection.trialRequests(), pcId: pcId, branchId: branch);
    await waitFor('verify', () async => (await auth.reload())?.emailVerified ?? false);
    await account.requestTrial(
        details: const OwnerDetails(showroom: 'Sim Motors', owner: 'Sim Owner', phone: '0300-0000000', email: email));
    await waitFor('approve', () async => (await account.status()).step == GoOnlineStep.upload);
    final ws = (await CloudAccount.savedWorkspace())!;

    SyncKeys.branchId = branch;
    final dir = await Directory.systemTemp.createTemp('go_online_sub_');
    Get.put<FileService>(await FileService().initWithRoot(dir.path));
    final isar = (Get.put<IsarService>(await IsarService().init())).isar;
    await isar.writeTxn(() async {
      for (var i = 0; i < 3; i++) {
        await isar.bikes.put(Bike()
          ..engineNumber = 'SUB-E$i'
          ..chassisNumber = 'SUB-C$i'
          ..model = 'Yamaha'
          ..brand = 'YBR125'
          ..color = 'Grey'
          ..modelYear = 2025
          ..purchasePrice = 300000
          ..cashSalePrice = 360000
          ..status = BikeStatusEnum.available);
      }
    });
    final store = CloudConnection.store();
    var lastRun = const PublishRun(status: PublishStatus.offline);
    final sync = Get.put(CloudSyncService(
        publish: (w) async => lastRun = await Publisher(isar, store, workspace: w).run(), every: null));
    await account.markUploadApproved();
    await sync.syncNow();
    expect((sync.state.value, lastRun.published), (SyncIndicatorState.synced, 3));

    // 2. The real subscription: trial, banner, the panel.
    final status = Get.put(CloudStatusService(read: CloudConnection.subscriptionReader(), every: null));
    await status.refresh();
    // ignore: avoid_print
    print('SIM_SUB trial: ${status.status!.kind.name}, "${status.status!.banner}", ${status.status!.untilText}');
    expect(status.status!.kind, CloudPlanKind.trial);
    expect(status.status!.banner, startsWith('Trial: '));
    final exportFile = File('${dir.path}/online copy.json');
    var turnedOff = 0;
    final c = Get.put(CloudSubscriptionController(
      status: status,
      // Back up this PC: here it also writes what reached the cloud, to check it.
      backUp: () async {
        await CloudExport(store, workspace: ws).writeTo(exportFile);
        return exportFile.path;
      },
      turnOff: () async {
        await account.signOut();
        await status.forget();
        await sync.syncNow();
      },
      onTurnedOff: () => turnedOff++,
    ));
    await tester.pumpWidget(GetMaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const Scaffold(body: SingleChildScrollView(padding: EdgeInsets.all(24), child: CloudSubscriptionPanel())),
    ));
    await tester.pump();
    expect(find.text('Free trial'), findsOneWidget);
    expect(find.text(status.status!.banner!), findsOneWidget);

    // 3. Back up this PC (and the whole online copy read back).
    await tester.tap(find.byKey(const Key('cloud.backup')));
    while (c.busy.value) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    await tester.pump();
    final exported = jsonDecode(await exportFile.readAsString()) as Map<String, dynamic>;
    // ignore: avoid_print
    print('SIM_EXPORT ${(exported['records'] as List).length} records, "${c.message.value}"');
    expect((exported['records'] as List).length, 3);
    expect(c.error.value, isEmpty);

    // 4. The trial ends unpaid: the banner says so and the rules stop the sync.
    await waitFor('expire', () async {
      await status.refresh();
      return status.status?.kind == CloudPlanKind.unpaid;
    });
    await tester.pump();
    // ignore: avoid_print
    print('SIM_SUB unpaid: "${status.status!.banner}"');
    expect(status.status!.banner, contains('Sync stopped. Pay within 4 days'));
    final bike = (await isar.bikes.filter().engineNumberEqualTo('SUB-E1').findFirst())!;
    await isar.writeTxn(() => isar.bikes.put(bike..cashSalePrice = 365000));
    await sync.syncNow();
    // ignore: avoid_print
    print('SIM_SYNC after trial end: ${sync.state.value.name}, "${sync.message.value}"');
    expect(sync.state.value, SyncIndicatorState.needsAttention);
    expect(sync.message.value, contains('plan'));

    // 5. Paid: the plan shows, the sync runs again and sends the change.
    await waitFor('paid', () async {
      await status.refresh();
      return status.status?.kind == CloudPlanKind.active;
    });
    await tester.pump();
    // ignore: avoid_print
    print('SIM_SUB paid: ${status.status!.title}, ${status.status!.untilText}, banner ${status.status!.banner}');
    expect(find.textContaining('Paid until'), findsOneWidget);
    await sync.syncNow();
    // ignore: avoid_print
    print('SIM_SYNC after payment: ${sync.state.value.name}, ${lastRun.published} record');
    expect((sync.state.value, lastRun.published), (SyncIndicatorState.synced, 1));

    // 6. Turn off Cloud: confirm, signed out, nothing shown, PC data kept.
    await tester.tap(find.byKey(const Key('cloud.turnOff')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('keeps all its data'), findsOneWidget);
    await tester.tap(find.byKey(const Key('cloud.turnOffConfirm')));
    final end = DateTime.now().add(const Duration(seconds: 30));
    while (turnedOff == 0 && DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 200));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    // ignore: avoid_print
    print('SIM_TURN_OFF: signed in ${auth.currentUser != null}, sync ${sync.state.value.name}, '
        'bikes on PC ${await isar.bikes.count()}');
    expect(turnedOff, 1);
    expect(auth.currentUser, isNull);
    expect(status.subscription.value, isNull);
    expect(sync.state.value, SyncIndicatorState.hidden);
    expect(await isar.bikes.count(), 3);

    await isar.close(deleteFromDisk: true);
    // ignore: avoid_print
    print('SIM_DONE');
  }, timeout: const Timeout(Duration(minutes: 30)), skip: phase != 'subscription');
  testWidgets('Pay / Renew: proof, rejected, sent again, accepted (screen 3)', (tester) async {
    expect(email, startsWith('sim-'), reason: 'pass --dart-define=EMAIL=sim-…@example.com');
    final auth = _NoMailAuth(FirebaseCloudAuth());
    if (auth.currentUser != null) await auth.signOut();

    // 1. Online, then the trial ends unpaid.
    final user = await auth.signUp(email, password);
    // ignore: avoid_print
    print('SIM_UID=${user.uid}');
    final pcId = 'SIM-PC-${email.substring(4, email.indexOf('@')).toUpperCase()}';
    final account = CloudAccount(auth, CloudConnection.trialRequests(), pcId: pcId, branchId: 'sim-branch');
    await waitFor('verify', () async => (await auth.reload())?.emailVerified ?? false);
    await account.requestTrial(
        details: const OwnerDetails(showroom: 'Sim Motors', owner: 'Sim Owner', phone: '0300-0000000', email: email));
    await waitFor('approve', () async => (await account.status()).step == GoOnlineStep.upload);
    await account.markUploadApproved();
    final ws = (await CloudAccount.savedWorkspace())!;
    final proofs = CloudConnection.paymentProofs();
    final status = Get.put(CloudStatusService(
        read: CloudConnection.subscriptionReader(), readProof: proofs.read, every: null));
    await waitFor('expire', () async {
      await status.refresh();
      return status.status?.kind == CloudPlanKind.unpaid;
    });
    expect(status.status!.canPay, isTrue);

    // 2. Pay / Renew on screen with the real plans (and test accounts if the
    //    developer has not set any yet), a real picture made small.
    final real = await CloudOffer.load(FirestorePlanSource());
    final offer = CloudOffer(
      plans: real.plans,
      trialDays: real.trialDays,
      lifetimeDiscountPercent: real.lifetimeDiscountPercent,
      accounts: real.accounts.methods.isEmpty
          ? const PaymentAccounts(jazzCash: '0300-0000000', accountNumber: 'SIM-0000')
          : real.accounts,
    );
    final r = Random(7);
    final photo = img.Image(width: 2400, height: 1800);
    for (final px in photo) {
      px.setRgb(r.nextInt(256), r.nextInt(256), r.nextInt(256));
    }
    final c = Get.put(PayController(
      loadOffer: () async => offer,
      store: proofs,
      workspace: CloudAccount.savedWorkspace,
      isLifetime: () => false,
      pickImage: () async => img.encodePng(photo),
      onSent: status.refresh,
    ));
    await c.load();
    await tester.pumpWidget(GetMaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const Scaffold(body: SingleChildScrollView(padding: EdgeInsets.all(24), child: PayPanel())),
    ));
    await tester.pump();
    Future<void> settle(bool Function() busy) async {
      final end = DateTime.now().add(const Duration(seconds: 60));
      while (busy() && DateTime.now().isBefore(end)) {
        await tester.pump(const Duration(milliseconds: 200));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
      await tester.pump();
    }

    Future<void> tapKey(String k) async {
      await tester.ensureVisible(find.byKey(Key(k)));
      await tester.pump();
      await tester.tap(find.byKey(Key(k)));
    }

    await tapKey('pay.pickReceipt');
    await settle(() => c.picking.value || c.image.value == null && c.imageError.value.isEmpty);
    // ignore: avoid_print
    print('SIM_PICTURE ${c.image.value?.length} bytes from ${photo.width}x${photo.height}');
    expect(c.image.value!.length, lessThanOrEqualTo(ReceiptImage.maxBytes));
    await tester.enterText(find.byKey(const Key('pay.tid')), 'SIM-TID-1');
    await tapKey('pay.send');
    await settle(() => c.sending.value);
    // ignore: avoid_print
    print('SIM_SENT error "${c.error.value}", waiting ${c.waiting}');
    expect(c.error.value, isEmpty);
    expect(find.byKey(const Key('pay.waiting')), findsOneWidget);
    await status.refresh();
    expect(status.status!.kind, CloudPlanKind.paymentPending);

    // 3. What the rules refuse: a second proof while one waits, a proof
    //    marked paid by the owner, another showroom's proof.
    final raw = _Raw(CloudConnection.projectId);
    final second = await raw.write('payment_proofs/$ws',
        {'planId': 'x', 'planName': 'x', 'amountPkr': 1, 'method': 'bank', 'tid': 'T2', 'status': 'sent'});
    final selfPaid = await raw.write('payment_proofs/$ws', {'tid': 'T3', 'status': 'paid'});
    final other = await raw.write('payment_proofs/not-mine', {'tid': 'T4', 'status': 'sent'});
    // ignore: avoid_print
    print('SIM_RULES second $second, self-paid $selfPaid, other $other');
    expect((second, selfPaid, other), (403, 403, 403));

    // 4. Rejected: the reason on the banner and the screen; send again.
    await waitFor('proofreject', () async {
      await status.refresh();
      return status.subscription.value?.proof?.status == ProofStatus.rejected;
    });
    // ignore: avoid_print
    print('SIM_REJECTED "${status.status!.banner}"');
    expect(status.status!.banner, contains('Sim: TID not found'));
    await c.load();
    await tester.pump();
    expect(find.byKey(const Key('pay.rejected')), findsOneWidget);
    c.removeReceipt();
    await tester.enterText(find.byKey(const Key('pay.tid')), 'SIM-TID-2');
    await tapKey('pay.send');
    await settle(() => c.sending.value);
    expect((c.error.value, c.waiting), ('', true));

    // 5. Accepted: the plan sent is active.
    // The License Manager writes the plan, then closes the proof: wait for both.
    await waitFor('proofaccept', () async {
      await status.refresh();
      return status.status?.kind == CloudPlanKind.active &&
          status.subscription.value?.proof?.status == ProofStatus.paid;
    });
    // ignore: avoid_print
    print('SIM_PAID ${status.status!.title}, ${status.status!.untilText}');
    expect(status.status!.title, c.plan.value!.name);
    expect(status.subscription.value!.proof!.status, ProofStatus.paid);

    await auth.signOut();
    // ignore: avoid_print
    print('SIM_DONE');
  }, timeout: const Timeout(Duration(minutes: 30)), skip: phase != 'payment');
  testWidgets('Plan categories: Your plan, upgrade with credit, remembered after Turn off', (tester) async {
    expect(email, startsWith('sim-'), reason: 'pass --dart-define=EMAIL=sim-…@example.com');
    final auth = _NoMailAuth(FirebaseCloudAuth());
    if (auth.currentUser != null) await auth.signOut();

    // 1. Online on the trial; the developer marks Basic paid (tool: paid).
    final user = await auth.signUp(email, password);
    // ignore: avoid_print
    print('SIM_UID=${user.uid}');
    final pcId = 'SIM-PC-${email.substring(4, email.indexOf('@')).toUpperCase()}';
    final account = CloudAccount(auth, CloudConnection.trialRequests(), pcId: pcId, branchId: 'sim-branch');
    await waitFor('verify', () async => (await auth.reload())?.emailVerified ?? false);
    await account.requestTrial(
        details: const OwnerDetails(showroom: 'Sim Motors', owner: 'Sim Owner', phone: '0300-0000000', email: email));
    await waitFor('approve', () async => (await account.status()).step == GoOnlineStep.upload);
    await account.markUploadApproved();
    final proofs = CloudConnection.paymentProofs();
    final status = Get.put(CloudStatusService(
        read: CloudConnection.subscriptionReader(), readProof: proofs.read, every: null));
    final real = await CloudOffer.load(FirestorePlanSource());
    // ignore: avoid_print
    print('SIM_CATEGORIES ${real.plans.map((p) => '${p.name}(${p.rank})').join(', ')}');
    expect(real.plans.map((p) => p.name), ['Basic', 'Pro', 'Max']);
    final basic = real.plans[0], pro = real.plans[1];
    await waitFor('paid', () async {
      await status.refresh();
      return status.status?.kind == CloudPlanKind.active;
    });
    final paid = status.subscription.value!;
    // ignore: avoid_print
    print('SIM_BASIC ${paid.planLabel} from ${paid.paidFrom} until ${paid.paidUntil}, Rs ${paid.pricePaidPkr}, '
        'phones ${paid.phones}, branches ${paid.branches}, staff ${paid.staff}');
    expect((paid.planId, paid.period, paid.pricePaidPkr), (basic.id, BillingPeriod.monthly, basic.priceOf(BillingPeriod.monthly)));

    // 2. Your plan on screen: Basic · Monthly, Pro and Max offered with the credit.
    final sc = Get.put(CloudSubscriptionController(
      status: status,
      backUp: () async => 'none',
      turnOff: () async {},
      loadOffer: () async => real,
      isLifetime: () => false,
      onUpgrade: (_, __) {},
    ));
    await sc.loadPlans();
    await tester.pumpWidget(GetMaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const Scaffold(body: SingleChildScrollView(padding: EdgeInsets.all(24), child: CloudSubscriptionPanel())),
    ));
    await tester.pump();
    expect(find.text('Basic · Monthly'), findsOneWidget);
    expect(find.byKey(Key('cloud.upgrade.${basic.id}')), findsNothing);
    expect(find.byKey(Key('cloud.upgrade.${pro.id}')), findsOneWidget);
    final up = sc.upgrades.firstWhere((u) => u.plan.id == pro.id);
    // ignore: avoid_print
    print('SIM_UPGRADE_QUOTE ${up.plan.name} ${up.period.label}: price ${up.quote.pricePkr}, '
        'credit ${up.quote.creditPkr}, due ${up.quote.duePkr}');
    expect(up.quote.kind, PaymentKind.upgrade);

    // 3. Pay the upgrade: the proof carries kind, period and credit.
    final offer = CloudOffer(
      plans: real.plans,
      trialDays: real.trialDays,
      lifetimeDiscountPercent: real.lifetimeDiscountPercent,
      accounts: real.accounts.methods.isEmpty ? const PaymentAccounts(jazzCash: '0300-0000000') : real.accounts,
    );
    final c = Get.put(PayController(
      loadOffer: () async => offer,
      store: proofs,
      workspace: CloudAccount.savedWorkspace,
      isLifetime: () => false,
      pickImage: () async => null,
      subscription: () => status.subscription.value,
      initialPlanId: pro.id,
      initialPeriod: BillingPeriod.monthly,
      onSent: status.refresh,
    ));
    await c.load();
    expect(c.plans.map((p) => p.id), contains(basic.id), reason: 'Basic is the own plan: Renew');
    expect((c.quote!.kind, c.amount), (PaymentKind.upgrade, up.quote.duePkr));
    c
      ..chooseMethod(c.offer.value!.accounts.methods.first)
      ..tid.value = 'SIM-UPGRADE-1';
    await c.submit();
    expect(c.error.value, '');
    final ws = (await CloudAccount.savedWorkspace())!;
    final raw = _Raw(CloudConnection.projectId);
    // ignore: avoid_print
    print('SIM_PROOF_SENT due ${c.amount}');

    // 4. Accepted (tool: proofaccept): Pro from today, worth its full price.
    await waitFor('proofaccept', () async {
      await status.refresh();
      return status.subscription.value?.planId == pro.id && status.subscription.value?.proof?.status == ProofStatus.paid;
    });
    final now = status.subscription.value!;
    // ignore: avoid_print
    print('SIM_UPGRADED ${now.planLabel} from ${now.paidFrom} until ${now.paidUntil}, worth Rs ${now.pricePaidPkr}, '
        'phones ${now.phones}, branches ${now.branches}, staff ${now.staff}');
    expect((now.period, now.pricePaidPkr, now.phones), (BillingPeriod.monthly, pro.priceOf(BillingPeriod.monthly), pro.phones));
    expect(now.paidUntil!.difference(now.paidFrom!).inDays, 30);
    expect(await raw.write('payment_proofs/$ws', {'tid': 'T9', 'status': 'paid'}), 403);

    // 5. Turn off Cloud remembers Pro · Monthly for the card.
    await UpgradeCloudController.rememberPlan(now);
    final prefs = await SharedPreferences.getInstance();
    // ignore: avoid_print
    print('SIM_REMEMBERED ${prefs.getString(UpgradeCloudController.rememberedPlanKey)}');
    expect(UpgradeCloudController.readRemembered(prefs)!.plan, '${pro.name} · Monthly');
    await prefs.remove(UpgradeCloudController.rememberedPlanKey);

    await auth.signOut();
    Get.reset();
    // ignore: avoid_print
    print('SIM_DONE');
  }, timeout: const Timeout(Duration(minutes: 30)), skip: phase != 'categories');
  testWidgets('Release after restore: held, Not now, Send (release dialog)', (tester) async {
    expect(email, startsWith('sim-'), reason: 'pass --dart-define=EMAIL=sim-…@example.com');
    final auth = _NoMailAuth(FirebaseCloudAuth());
    if (auth.currentUser != null) await auth.signOut();

    // 1. Online with 3 bikes.
    final user = await auth.signUp(email, password);
    // ignore: avoid_print
    print('SIM_UID=${user.uid}');
    final pcId = 'SIM-PC-${email.substring(4, email.indexOf('@')).toUpperCase()}';
    const branch = 'sim-branch';
    final account = CloudAccount(auth, CloudConnection.trialRequests(), pcId: pcId, branchId: branch);
    await waitFor('verify', () async => (await auth.reload())?.emailVerified ?? false);
    await account.requestTrial(
        details: const OwnerDetails(showroom: 'Sim Motors', owner: 'Sim Owner', phone: '0300-0000000', email: email));
    await waitFor('approve', () async => (await account.status()).step == GoOnlineStep.upload);
    final ws = (await CloudAccount.savedWorkspace())!;
    SyncKeys.branchId = branch;
    final dir = await Directory.systemTemp.createTemp('go_online_restore_');
    final files = Get.put<FileService>(await FileService().initWithRoot(dir.path));
    final isar = (Get.put<IsarService>(await IsarService().init())).isar;
    await isar.writeTxn(() async {
      for (var i = 0; i < 3; i++) {
        await isar.bikes.put(Bike()
          ..engineNumber = 'RST-E$i'
          ..chassisNumber = 'RST-C$i'
          ..model = 'Honda'
          ..brand = 'CG125'
          ..color = 'Red'
          ..modelYear = 2025
          ..purchasePrice = 250000
          ..cashSalePrice = 300000
          ..status = BikeStatusEnum.available);
      }
    });
    final store = CloudConnection.store();
    final hold = files.cloudPublishHoldMarker;
    final sync = Get.put(CloudSyncService(
      publish: (w) => Publisher(isar, store, workspace: w, holdMarker: hold).run(),
      releaseHold: () => Publisher.releaseHold(hold),
      every: null,
    ));
    await account.markUploadApproved();
    await sync.syncNow();
    expect(sync.state.value, SyncIndicatorState.synced);
    Future<int> liveBikes() async =>
        (await CloudExport.readAll(store, ws)).where((r) => r.type == 'bike' && !r.deleted).length;
    expect(await liveBikes(), 3);

    // 2. A backup restore (as BackupService does it): the marker, and the
    //    restored data has one bike less.
    await hold.writeAsString('backup restore', flush: true);
    await isar.writeTxn(() => isar.bikes.filter().engineNumberEqualTo('RST-E2').deleteAll());
    await sync.syncNow();
    // ignore: avoid_print
    print('SIM_HELD ${sync.state.value.name}, "${sync.held.value}", cloud bikes ${await liveBikes()}');
    expect((sync.state.value, sync.held.value), (SyncIndicatorState.needsAttention, 'backup restore'));
    expect(await liveBikes(), 3, reason: 'nothing sent while held');

    // 3. The dialog opens by itself once; Not now keeps everything held.
    await tester.pumpWidget(GetMaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const Scaffold(body: Center(child: SyncIndicator(expanded: true))),
    ));
    await tester.pump();
    ReleaseRestoreDialog.maybePrompt();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Send this restored data online?'), findsOneWidget);
    expect(find.textContaining('restored from a backup'), findsOneWidget);
    await tester.tap(find.byKey(const Key('cloud.releaseLater')));
    await tester.pump(const Duration(milliseconds: 500));
    await sync.syncNow();
    expect((await hold.exists(), await liveBikes()), (true, 3));

    // 4. The sync icon asks again; Send: the online copy matches the PC.
    await tester.tap(find.byKey(const Key('cloud.syncIndicator')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('cloud.releaseSend')));
    final end = DateTime.now().add(const Duration(seconds: 60));
    while (find.byType(ReleaseRestoreDialog).evaluate().isNotEmpty && DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 200));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    // ignore: avoid_print
    print('SIM_SENT ${sync.state.value.name}, marker ${await hold.exists()}, cloud bikes ${await liveBikes()}');
    expect((sync.state.value, sync.held.value, await hold.exists()), (SyncIndicatorState.synced, null, false));
    expect(await liveBikes(), 2);

    await isar.close(deleteFromDisk: true);
    await auth.signOut();
    // ignore: avoid_print
    print('SIM_DONE');
  }, timeout: const Timeout(Duration(minutes: 30)), skip: phase != 'restore');
  test('Publish on each change', () async {
    expect(email, startsWith('sim-'), reason: 'pass --dart-define=EMAIL=sim-…@example.com');
    final auth = _NoMailAuth(FirebaseCloudAuth());
    if (auth.currentUser != null) await auth.signOut();
    final user = await auth.signUp(email, password);
    // ignore: avoid_print
    print('SIM_UID=${user.uid}');
    final pcId = 'SIM-PC-${email.substring(4, email.indexOf('@')).toUpperCase()}';
    const branch = 'sim-branch';
    final account = CloudAccount(auth, CloudConnection.trialRequests(), pcId: pcId, branchId: branch);
    await waitFor('verify', () async => (await auth.reload())?.emailVerified ?? false);
    await account.requestTrial(
        details: const OwnerDetails(showroom: 'Sim Motors', owner: 'Sim Owner', phone: '0300-0000000', email: email));
    await waitFor('approve', () async => (await account.status()).step == GoOnlineStep.upload);
    final ws = (await CloudAccount.savedWorkspace())!;
    SyncKeys.branchId = branch;
    final dir = await Directory.systemTemp.createTemp('go_online_change_');
    Get.put<FileService>(await FileService().initWithRoot(dir.path));
    final isar = (Get.put<IsarService>(await IsarService().init())).isar;
    Bike bike(String e) => Bike()
      ..engineNumber = 'CHG-E$e'
      ..chassisNumber = 'CHG-C$e'
      ..model = 'Suzuki'
      ..brand = 'GS150'
      ..color = 'Black'
      ..modelYear = 2025
      ..purchasePrice = 280000
      ..cashSalePrice = 330000
      ..status = BikeStatusEnum.available;
    await isar.writeTxn(() => isar.bikes.put(bike('0')));
    final store = CloudConnection.store();
    final sync = CloudSyncService(
      publish: (w) => Publisher(isar, store, workspace: w).run(),
      every: null,
      changes: CloudRecords.changes(isar),
      quiet: const Duration(seconds: 2),
    );
    await account.markUploadApproved();
    await sync.syncNow();
    sync.onInit(); // starts listening to the database
    Future<Map<String, Object?>> cloudBikes() async => {
          for (final r in await CloudExport.readAll(store, ws))
            if (r.type == 'bike' && !r.deleted) r.data['engineNumber'] as String: r.data['cashSalePricePaisa'],
        };
    expect(await cloudBikes(), {'CHG-E0': 33000000});

    // A price edit and a new bike, as the app writes them; nobody taps sync.
    final started = DateTime.now();
    final b0 = (await isar.bikes.filter().engineNumberEqualTo('CHG-E0').findFirst())!;
    await isar.writeTxn(() => isar.bikes.put(b0..cashSalePrice = 335000));
    await isar.writeTxn(() => isar.bikes.put(bike('1')));
    final end = DateTime.now().add(const Duration(seconds: 60));
    var seen = <String, Object?>{};
    while (DateTime.now().isBefore(end)) {
      await Future<void>.delayed(const Duration(seconds: 2));
      seen = await cloudBikes();
      if (seen.length == 2 && seen['CHG-E0'] == 33500000) break;
    }
    // ignore: avoid_print
    print('SIM_CHANGE online after ${DateTime.now().difference(started).inSeconds}s: $seen, ${sync.state.value.name}');
    expect(seen, {'CHG-E0': 33500000, 'CHG-E1': 33000000});
    expect(sync.state.value, SyncIndicatorState.synced);

    sync.onClose();
    await isar.close(deleteFromDisk: true);
    await auth.signOut();
    // ignore: avoid_print
    print('SIM_DONE');
  }, timeout: const Timeout(Duration(minutes: 30)), skip: phase != 'change');
  testWidgets('Pair a phone: deny, allow, limit, revoke (screen 4)', (tester) async {
    expect(email, startsWith('sim-'), reason: 'pass --dart-define=EMAIL=sim-…@example.com');
    final auth = _NoMailAuth(FirebaseCloudAuth());
    if (auth.currentUser != null) await auth.signOut();

    // 1. Online with 2 bikes.
    final user = await auth.signUp(email, password);
    // ignore: avoid_print
    print('SIM_UID=${user.uid}');
    final pcId = 'SIM-PC-${email.substring(4, email.indexOf('@')).toUpperCase()}';
    const branch = 'sim-branch';
    final account = CloudAccount(auth, CloudConnection.trialRequests(), pcId: pcId, branchId: branch);
    await waitFor('verify', () async => (await auth.reload())?.emailVerified ?? false);
    await account.requestTrial(
        details: const OwnerDetails(showroom: 'Sim Motors', owner: 'Sim Owner', phone: '0300-0000000', email: email));
    await waitFor('approve', () async => (await account.status()).step == GoOnlineStep.upload);
    final ws = (await CloudAccount.savedWorkspace())!;
    SyncKeys.branchId = branch;
    final dir = await Directory.systemTemp.createTemp('go_online_pair_');
    Get.put<FileService>(await FileService().initWithRoot(dir.path));
    final isar = (Get.put<IsarService>(await IsarService().init())).isar;
    await isar.writeTxn(() async {
      for (var i = 0; i < 2; i++) {
        await isar.bikes.put(Bike()
          ..engineNumber = 'PAIR-E$i'
          ..chassisNumber = 'PAIR-C$i'
          ..model = 'Honda'
          ..brand = 'CD70'
          ..color = 'Red'
          ..modelYear = 2025
          ..purchasePrice = 150000
          ..cashSalePrice = 180000
          ..status = BikeStatusEnum.available);
      }
    });
    await account.markUploadApproved();
    expect((await Publisher(isar, CloudConnection.store(), workspace: ws).run()).status, PublishStatus.synced);

    // 2. Two phones (anonymous logins); nothing is readable before pairing.
    final owners = await _SimPhone.signUp('Sim Phone');
    final stranger = await _SimPhone.signUp('Unknown phone');
    // ignore: avoid_print
    print('SIM_PHONES ${owners.uid} ${stranger.uid}');
    expect(await owners.readRecords(ws), 403);

    final pairings = CloudConnection.pairings();
    PairPhoneController make() => PairPhoneController(
          store: pairings,
          workspace: () async => ws,
          showroom: () => 'Sim Motors',
          phoneLimit: () async => 1,
          pollEvery: const Duration(seconds: 2),
        );
    var c = Get.put(make());
    await c.start();
    expect(c.stage.value, PairStage.waiting);
    await tester.pumpWidget(GetMaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const Scaffold(body: SingleChildScrollView(padding: EdgeInsets.all(24), child: PairPhonePanel())),
    ));
    await tester.pump();
    Future<void> until(bool Function() done) async {
      final end = DateTime.now().add(const Duration(seconds: 60));
      while (!done() && DateTime.now().isBefore(end)) {
        await tester.pump(const Duration(milliseconds: 300));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
      await tester.pump();
    }

    // 3. A stranger asks first: the owner denies; it still reads nothing.
    final code1 = c.code.value;
    expect(await stranger.ask('000000'), isNot(200), reason: 'no such code');
    expect(await stranger.ask(code1), 200);
    expect(await owners.ask(code1), 403, reason: 'one phone per code');
    await until(() => c.stage.value == PairStage.requested);
    expect(find.textContaining('Unknown phone'), findsOneWidget);
    await tester.tap(find.byKey(const Key('pair.deny')));
    await until(() => c.stage.value == PairStage.denied);
    expect(await stranger.readRecords(ws), 403);

    // 4. New code; the owner's phone asks (as the QR would give it); Allow.
    await tester.tap(find.byKey(const Key('pair.newCode')));
    await until(() => c.stage.value == PairStage.waiting && c.code.value != code1);
    final scanned = PairingCode.fromQr(c.qrText)!;
    expect(await owners.ask(scanned), 200);
    await until(() => c.stage.value == PairStage.requested);
    await tester.tap(find.byKey(const Key('pair.allow')));
    await until(() => c.stage.value == PairStage.paired);
    expect(find.byKey(const Key('pair.paired')), findsOneWidget);
    final (status, pairedWs) = await owners.pairing(scanned);
    final records = await owners.readRecords(ws);
    final write = await owners.writeRecord(ws);
    final selfAdd = await stranger.addMember(ws, scanned);
    // ignore: avoid_print
    print('SIM_PAIRED $status $pairedWs, phone reads $records, writes $write, stranger self-add $selfAdd');
    expect((status, pairedWs, records, write, selfAdd), ('paired', ws, 200, 403, 403));
    expect(owners.lastRecordCount, 2);
    final phones = await pairings.phones(ws);
    expect(phones.where((p) => p.active).map((p) => p.name), ['Sim Phone']);

    // 5. The trial allows one phone: no new code.
    await c.close();
    Get.delete<PairPhoneController>();
    c = Get.put(make());
    await c.start();
    expect(c.stage.value, PairStage.full);

    // 6. Revoke: the phone reads nothing any more.
    await pairings.revoke(ws, owners.uid);
    final afterRevoke = await owners.readRecords(ws);
    // ignore: avoid_print
    print('SIM_REVOKED phone reads $afterRevoke');
    expect(afterRevoke, 403);

    await c.close();
    final left = [for (final code in [code1, scanned]) await pairings.read(code)];
    // ignore: avoid_print
    print('SIM_CODES left ${left.map((p) => p?.status.name)}');
    await isar.close(deleteFromDisk: true);
    await auth.signOut();
    // ignore: avoid_print
    print('SIM_DONE');
  }, timeout: const Timeout(Duration(minutes: 30)), skip: phase != 'pair');
}

/// A phone, simulated: an anonymous Firebase login and plain REST calls,
/// as the phone app will make them.
class _SimPhone {
  _SimPhone._(this.uid, this.idToken, this.name);
  final String uid;
  final String idToken;
  final String name;
  int lastRecordCount = 0;

  static String get _project => DefaultFirebaseOptions.windows.projectId;
  static String get _docs => 'projects/$_project/databases/(default)/documents';
  static const _base = 'https://firestore.googleapis.com/v1';

  static Future<_SimPhone> signUp(String name) async {
    final r = await http.post(
      Uri.parse('https://identitytoolkit.googleapis.com/v1/accounts:signUp'
          '?key=${DefaultFirebaseOptions.windows.apiKey}'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode({'returnSecureToken': true}),
    );
    if (r.statusCode != 200) {
      throw StateError('Anonymous sign-in failed (${r.statusCode}): turn on Anonymous in Firebase Authentication');
    }
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    return _SimPhone._(j['localId'] as String, j['idToken'] as String, name);
  }

  Map<String, String> get _h => {'authorization': 'Bearer $idToken', 'content-type': 'application/json'};

  Future<int> _commit(List<Map<String, Object?>> writes) async =>
      (await http.post(Uri.parse('$_base/$_docs:commit'), headers: _h, body: jsonEncode({'writes': writes})))
          .statusCode;

  /// Enter Pairing Code: asks on [code].
  Future<int> ask(String code) => _commit([
        {
          'update': {
            'name': '$_docs/pairings/$code',
            'fields': FirestoreCodec.encodeFields({'status': 'requested', 'phoneUid': uid, 'phoneName': name}),
          },
          'updateMask': {
            'fieldPaths': ['status', 'phoneUid', 'phoneName']
          },
          'currentDocument': {'exists': true},
          'updateTransforms': [
            {'fieldPath': 'requestedAt', 'setToServerValue': 'REQUEST_TIME'}
          ],
        }
      ]);

  Future<(String, String)> pairing(String code) async {
    final r = await http.get(Uri.parse('$_base/$_docs/pairings/$code'), headers: _h);
    if (r.statusCode != 200) return ('http ${r.statusCode}', '');
    final f = FirestoreCodec.decodeFields((jsonDecode(r.body) as Map)['fields'] as Map<String, dynamic>?);
    return ('${f['status']}', '${f['ws']}');
  }

  Future<int> readRecords(String ws) async {
    final r = await http.get(Uri.parse('$_base/$_docs/workspaces/$ws/records?pageSize=50'), headers: _h);
    if (r.statusCode == 200) lastRecordCount = (((jsonDecode(r.body) as Map)['documents'] as List?) ?? []).length;
    return r.statusCode;
  }

  Future<int> writeRecord(String ws) => _commit([
        {
          'update': {
            'name': '$_docs/workspaces/$ws/records/bike_phone',
            'fields': FirestoreCodec.encodeFields({'branchId': 'sim-branch', 'seq': 999, 'deleted': false}),
          }
        }
      ]);

  Future<int> addMember(String ws, String code) => _commit([
        {
          'update': {
            'name': '$_docs/workspaces/$ws/members/$uid',
            'fields': FirestoreCodec.encodeFields(
                {'name': name, 'role': 'ownerPhone', 'status': 'active', 'code': code}),
          },
          'updateTransforms': [
            {'fieldPath': 'pairedAt', 'setToServerValue': 'REQUEST_TIME'}
          ],
        }
      ]);
}

Map<String, Object?> _request(String email, {String status = 'pending'}) => {
      'showroom': 'Sim Motors',
      'owner': 'Sim',
      'phone': '0300',
      'email': email,
      'pcId': 'SIM-PC',
      'branchId': 'sim-branch',
      'status': status,
    };

/// Plain Firestore REST calls as the signed-in owner, to check what the
/// rules refuse. Returns the HTTP status.
class _Raw {
  _Raw(this.projectId);
  final String projectId;
  late final http.Client _c = IdTokenClient(http.Client(),
      token: ({bool refresh = false}) async => FirebaseAuth.instance.currentUser?.getIdToken(refresh));

  Uri _u(String path) =>
      Uri.parse('https://firestore.googleapis.com/v1/projects/$projectId/databases/(default)/documents/$path');

  Future<int> read(String path) async => (await _c.get(_u(path))).statusCode;

  /// Writes [data]; [serverTime] fields get the server's time (as the app's
  /// serverTimestamp does), so a refusal is about the field under test.
  Future<int> write(String path, Map<String, Object?> data, {List<String> serverTime = const []}) async =>
      (await _c.post(
        Uri.parse('https://firestore.googleapis.com/v1/projects/$projectId/databases/(default)/documents:commit'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({
          'writes': [
            {
              'update': {
                'name': 'projects/$projectId/databases/(default)/documents/$path',
                'fields': FirestoreCodec.encodeFields(data),
              },
              if (serverTime.isNotEmpty)
                'updateTransforms': [
                  for (final f in serverTime) {'fieldPath': f, 'setToServerValue': 'REQUEST_TIME'}
                ],
            }
          ]
        }),
      ))
          .statusCode;
}
/// The real Firebase Auth, except that no verification mail goes out: the
/// dummy address must never be sent one (the tool marks it verified).
class _NoMailAuth implements CloudAuth {
  _NoMailAuth(this._real);
  final CloudAuth _real;
  int linksAsked = 0;

  @override
  CloudUser? get currentUser => _real.currentUser;
  @override
  Future<CloudUser> signUp(String email, String password) => _real.signUp(email, password);
  @override
  Future<CloudUser> signIn(String email, String password) => _real.signIn(email, password);
  @override
  Future<void> sendVerificationLink() async => linksAsked++;
  @override
  Future<CloudUser?> reload() => _real.reload();
  @override
  Future<Map<String, dynamic>> tokenClaims({bool refresh = false}) => _real.tokenClaims(refresh: refresh);
  @override
  Future<void> signOut() => _real.signOut();
}
// Authored by: Moazzam Samoo
