import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_account.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_sync_service.dart';
import 'package:tahir_showroom/app/features/cloud/domain/payment_proof.dart';

import 'cloud_fakes.dart';

/// Go Online, option A (plan §4.6): sign up, verify the email by link,
/// ask for a free trial, wait for the developer's approval, then read the
/// workspace from the login's claims.
void main() {
  late FakeCloudAuth auth;
  late MemoryTrialRequests requests;
  late CloudAccount account;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    auth = FakeCloudAuth();
    requests = MemoryTrialRequests();
    account = CloudAccount(auth, requests, pcId: 'PC-1', branchId: 'branch-main', clock: () => auth.now);
  });

  const owner = OwnerDetails(showroom: 'Ali Motors', owner: 'Ali', phone: '0300-1234567', email: 'ali@x.pk');

  test('a new PC starts at the account step', () async {
    expect((await account.status()).step, GoOnlineStep.account);
  });

  test('sign up creates the login, sends the link and waits for the click', () async {
    await account.signUp(owner, 'secret123');
    expect(auth.sentLinks, 1);
    final s = await account.status();
    expect((s.step, s.email), (GoOnlineStep.verifyEmail, 'ali@x.pk'));
  });

  test('the details are checked before anything is created', () async {
    Future<void> bad(OwnerDetails d, [String pw = 'secret123']) =>
        expectLater(account.signUp(d, pw), throwsA(isA<CloudAccountException>()));
    await bad(const OwnerDetails(showroom: ' ', owner: 'Ali', phone: '0300', email: 'ali@x.pk'));
    await bad(const OwnerDetails(showroom: 'A', owner: '', phone: '0300', email: 'ali@x.pk'));
    await bad(const OwnerDetails(showroom: 'A', owner: 'Ali', phone: ' ', email: 'ali@x.pk'));
    await bad(const OwnerDetails(showroom: 'A', owner: 'Ali', phone: '0300', email: 'not-an-email'));
    await bad(owner, 'short');
    expect(auth.users, isEmpty);
  });

  test('after the link is clicked the owner can ask for the trial', () async {
    await account.signUp(owner, 'secret123');
    auth.verify();
    expect((await account.status()).step, GoOnlineStep.requestTrial);
  });

  test('send again sends a new link, but not more than once a minute', () async {
    await account.signUp(owner, 'secret123');
    await expectLater(account.sendLinkAgain(), throwsA(isA<CloudAccountException>()));
    auth.now = auth.now.add(const Duration(seconds: 61));
    await account.sendLinkAgain();
    expect(auth.sentLinks, 2);
  });

  test('the trial request carries what the License Manager needs', () async {
    await account.signUp(owner, 'secret123');
    auth.verify();
    await account.requestTrial();

    final r = requests.docs['u1']!;
    expect(r, {
      'showroom': 'Ali Motors',
      'owner': 'Ali',
      'phone': '0300-1234567',
      'email': 'ali@x.pk',
      'pcId': 'PC-1',
      'branchId': 'branch-main',
      'status': 'pending',
    });
    expect(auth.tokenRefreshes, greaterThan(0), reason: 'the rules need email_verified in the token');
    expect((await account.status()).step, GoOnlineStep.waitingApproval);
  });

  group('the decision reaches the owner (a notification, even with the wizard closed)', () {
    late List<String> told;
    setUp(() {
      told = [];
      CloudAccount.onDecision = (step, reason) => told.add('${step.name}:$reason');
    });
    tearDown(() => CloudAccount.onDecision = null);

    test('approved: told once, not on every check after', () async {
      await account.signUp(owner, 'secret123');
      auth.verify();
      await account.requestTrial();
      await account.status();
      requests.docs['u1']!
        ..['status'] = 'approved'
        ..['workspace'] = 'ws-1';
      auth.claims = {'ws': 'ws-1', 'branch': 'branch-main', 'role': 'authority', 'device': 'PC-1'};
      await account.status();
      await account.status();
      expect(told, ['upload:']);
    });

    test('rejected: told with the reason', () async {
      await account.signUp(owner, 'secret123');
      auth.verify();
      await account.requestTrial();
      await account.status();
      requests.docs['u1']!
        ..['status'] = 'rejected'
        ..['reason'] = 'TID not found';
      await account.status();
      expect(told, ['rejected:TID not found']);
    });

    test('the paid plan is remembered on this PC, also offline', () async {
      await account.signUp(owner, 'secret123');
      auth.verify();
      await account.requestTrial(
          payment: const PaymentProof(planId: 'y', planName: 'Yearly', amountPkr: 1, method: PayMethod.bank, tid: 'T'));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(CloudAccount.paidPlanKey), 'Yearly');
      requests.offline = true;
      expect((await account.status()).paidPlan, 'Yearly');
    });
  });

  group('a paid plan is paid with the request (pay first)', () {
    const paid = PaymentProof(
        planId: 'p6', planName: '6 Months', amountPkr: 6400, method: PayMethod.jazzCash, tid: ' TX-77 ', image: [1, 2]);

    test('the payment goes with the request; the License Manager sees plan, amount, way, TID and picture', () async {
      await account.signUp(owner, 'secret123');
      auth.verify();
      await account.requestTrial(payment: paid);
      final r = requests.docs['u1']!;
      expect(r['status'], 'pending');
      expect([r['planId'], r['planName'], r['amountPkr'], r['method'], r['tid'], r['image']],
          ['p6', '6 Months', 6400, 'jazzCash', 'TX-77', 'AQI=']);
      final s = await account.status();
      expect(s.step, GoOnlineStep.waitingApproval);
      expect(s.paidPlan, '6 Months', reason: 'the waiting page says the payment is being checked');
    });

    test('a request already waiting can still get its payment (paid plan chosen after asking)', () async {
      await account.signUp(owner, 'secret123');
      auth.verify();
      await account.requestTrial();
      expect((await account.status()).paidPlan, isEmpty);
      await account.requestTrial(payment: paid);
      expect(requests.docs['u1']!['tid'], 'TX-77');
      expect((await account.status()).paidPlan, '6 Months');
    });

    test('a free trial request sends no payment fields', () async {
      await account.signUp(owner, 'secret123');
      auth.verify();
      await account.requestTrial();
      expect(requests.docs['u1']!.containsKey('planId'), isFalse);
    });
  });

  test('no trial request before the email is verified', () async {
    await account.signUp(owner, 'secret123');
    await expectLater(account.requestTrial(), throwsA(isA<CloudAccountException>()));
    expect(requests.docs, isEmpty);
  });

  test('a rejected request shows the reason and can be sent again', () async {
    await account.signUp(owner, 'secret123');
    auth.verify();
    await account.requestTrial();
    requests.docs['u1']!
      ..['status'] = 'rejected'
      ..['reason'] = 'Please call us first';

    final s = await account.status();
    expect((s.step, s.reason), (GoOnlineStep.rejected, 'Please call us first'));

    await account.requestTrial();
    expect(requests.docs['u1']!['status'], 'pending');
    expect(requests.docs['u1']!.containsKey('reason'), isFalse);
    expect((await account.status()).step, GoOnlineStep.waitingApproval);
  });

  test('approved: the workspace comes from the login claims and is remembered', () async {
    await account.signUp(owner, 'secret123');
    auth.verify();
    await account.requestTrial();
    requests.docs['u1']!
      ..['status'] = 'approved'
      ..['workspace'] = 'ws-abc123def4';
    auth.claims = {'ws': 'ws-abc123def4', 'branch': 'branch-main', 'role': 'authority', 'device': 'PC-1'};

    final s = await account.status();
    expect((s.step, s.workspace), (GoOnlineStep.upload, 'ws-abc123def4'));
    expect(await CloudAccount.savedWorkspace(), 'ws-abc123def4');
  });

  test('Turn off Cloud keeps the upload check of the workspace: signing in again goes straight to Connected', () async {
    await account.signUp(owner, 'secret123');
    auth.verify();
    await account.requestTrial();
    requests.docs['u1']!
      ..['status'] = 'approved'
      ..['workspace'] = 'ws-abc123def4';
    auth.claims = {'ws': 'ws-abc123def4', 'branch': 'branch-main', 'role': 'authority', 'device': 'PC-1'};
    await account.status();
    await account.markUploadApproved();
    await account.signOut(keepUploadApproval: true);
    expect(await CloudAccount.savedWorkspace(), isNull, reason: 'nothing syncs while Cloud is off');
    await account.signIn('ali@x.pk', 'secret123');
    expect((await account.status()).step, GoOnlineStep.connected);
  });

  test('approved but the claims are not in the token yet: still waiting', () async {
    await account.signUp(owner, 'secret123');
    auth.verify();
    await account.requestTrial();
    requests.docs['u1']!
      ..['status'] = 'approved'
      ..['workspace'] = 'ws-abc123def4';

    expect((await account.status()).step, GoOnlineStep.waitingApproval);
    expect(await CloudAccount.savedWorkspace(), isNull);
  });

  test('claims for another PC are not accepted', () async {
    await account.signUp(owner, 'secret123');
    auth.verify();
    await account.requestTrial();
    requests.docs['u1']!
      ..['status'] = 'approved'
      ..['workspace'] = 'ws-abc123def4';
    auth.claims = {'ws': 'ws-abc123def4', 'branch': 'branch-main', 'role': 'authority', 'device': 'PC-2'};

    final s = await account.status();
    expect(s.step, GoOnlineStep.wrongPc);
    expect(await CloudAccount.savedWorkspace(), isNull);
  });

  test('after the first upload is approved the PC is connected', () async {
    await account.signUp(owner, 'secret123');
    auth.verify();
    await account.requestTrial();
    requests.docs['u1']!
      ..['status'] = 'approved'
      ..['workspace'] = 'ws-abc123def4';
    auth.claims = {'ws': 'ws-abc123def4', 'branch': 'branch-main', 'role': 'authority', 'device': 'PC-1'};
    await account.status();

    await account.markUploadApproved();
    expect((await account.status()).step, GoOnlineStep.connected);
  });

  test('an approval of the first upload belongs to its workspace: a new workspace asks again', () async {
    await account.signUp(owner, 'secret123');
    auth.verify();
    await account.requestTrial();
    requests.docs['u1']!
      ..['status'] = 'approved'
      ..['workspace'] = 'ws-old0000001';
    auth.claims = {'ws': 'ws-old0000001', 'branch': 'branch-main', 'role': 'authority', 'device': 'PC-1'};
    await account.status();
    await account.markUploadApproved();
    expect(await CloudSyncService.connectedWorkspace(), 'ws-old0000001');

    // The old online copy was deleted; paying again gives a new workspace.
    requests.docs['u1']!['workspace'] = 'ws-new0000002';
    auth.claims = {...auth.claims, 'ws': 'ws-new0000002'};
    expect((await account.status()).step, GoOnlineStep.upload);
    expect(await CloudSyncService.connectedWorkspace(), isNull, reason: 'nothing is sent before the owner approves');
  });

  test('sign in with an existing login continues where it stopped', () async {
    auth.users['ali@x.pk'] = (uid: 'u7', password: 'secret123', verified: true);
    requests.docs['u7'] = {'status': 'pending', 'email': 'ali@x.pk'};
    await account.signIn('ali@x.pk', 'secret123');
    expect((await account.status()).step, GoOnlineStep.waitingApproval);
  });

  test('sign in with an existing login that never asked: the details are asked for the request', () async {
    auth.users['ali@x.pk'] = (uid: 'u7', password: 'secret123', verified: true);
    await account.signIn('ali@x.pk', 'secret123');
    expect((await account.status()).step, GoOnlineStep.requestTrial);
    await expectLater(account.requestTrial(), throwsA(isA<CloudAccountException>()));
    await account.requestTrial(details: owner);
    expect(requests.docs['u7']!['showroom'], 'Ali Motors');
  });

  test('the login was deleted online: this PC starts Go Online again from the account step', () async {
    await account.signUp(owner, 'secret123');
    auth.verify();
    await account.requestTrial();
    expect((await account.status()).step, GoOnlineStep.waitingApproval);

    auth.loginGone = true;
    expect((await account.status()).step, GoOnlineStep.account);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(CloudAccount.lastStepKey), isNull, reason: 'the Cloud card no longer says in progress');
  });

  test('the online copy was deleted (request closed): plans again, no free trial, and the old workspace is forgotten',
      () async {
    await account.signUp(owner, 'secret123');
    auth.verify();
    await account.requestTrial();
    requests.docs['u1']!
      ..['status'] = 'approved'
      ..['workspace'] = 'ws-abc123def4';
    auth.claims = {'ws': 'ws-abc123def4', 'branch': 'branch-main', 'role': 'authority', 'device': 'PC-1'};
    await account.status();
    await account.markUploadApproved();

    requests.docs['u1']!
      ..['status'] = 'closed'
      ..['deletedOn'] = '2026-12-05';
    auth.claims = {};
    final s = await account.status();
    expect((s.step, s.copyDeletedOn), (GoOnlineStep.requestTrial, '2026-12-05'));
    expect(await CloudAccount.savedWorkspace(), isNull);
    expect(await CloudSyncService.connectedWorkspace(), isNull);

    await account.requestTrial(
        payment: const PaymentProof(planId: 'y', planName: 'Yearly', amountPkr: 1, method: PayMethod.bank, tid: 'T'));
    expect(requests.docs['u1']!['status'], 'pending');
  });

  test('sign out forgets the workspace on this PC (the PC data stays)', () async {
    await account.signUp(owner, 'secret123');
    auth.verify();
    await account.requestTrial();
    requests.docs['u1']!
      ..['status'] = 'approved'
      ..['workspace'] = 'ws-abc123def4';
    auth.claims = {'ws': 'ws-abc123def4', 'branch': 'branch-main', 'role': 'authority', 'device': 'PC-1'};
    await account.status();

    await account.signOut();
    expect(await CloudAccount.savedWorkspace(), isNull);
    expect((await account.status()).step, GoOnlineStep.account);
  });

  group('messages', () {
    test('Firebase errors become plain words', () async {
      auth.users['ali@x.pk'] = (uid: 'u7', password: 'secret123', verified: true);
      await expectLater(
          account.signUp(owner, 'secret123'),
          throwsA(
              isA<CloudAccountException>().having((e) => e.message, 'message', contains('already has an account'))));
      await expectLater(
          account.signIn('ali@x.pk', 'wrong-pass'),
          throwsA(isA<CloudAccountException>()
              .having((e) => e.message, 'message', 'Sign-in failed. Check the email and password.')));
      auth.offline = true;
      await expectLater(account.signIn('ali@x.pk', 'secret123'),
          throwsA(isA<CloudAccountException>().having((e) => e.message, 'message', contains('internet'))));
    });

    test('the cloud refusing (rules) becomes a plain message, not a crash', () async {
      await account.signUp(owner, 'secret123');
      auth.verify();
      requests.refuse = true;
      await expectLater(account.status(),
          throwsA(isA<CloudAccountException>().having((e) => e.message, 'message', contains('online service'))));
    });

    test('status offline keeps the last known step', () async {
      await account.signUp(owner, 'secret123');
      auth.verify();
      await account.requestTrial();
      requests.offline = true;
      final s = await account.status();
      expect((s.step, s.offline), (GoOnlineStep.waitingApproval, true));
    });
  });

  test('claims are read from the ID token itself (null on Windows otherwise)', () {
    String part(Map<String, dynamic> m) => base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
    final token = '${part({'alg': 'RS256'})}.${part({'ws': 'ws-1', 'email_verified': true})}.sig';
    expect(CloudAccount.tokenClaims(token), {'ws': 'ws-1', 'email_verified': true});
    expect(() => CloudAccount.tokenClaims('nope'), throwsFormatException);
  });
}
// Authored by: Moazzam Samoo
