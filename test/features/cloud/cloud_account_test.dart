import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_account.dart';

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
          throwsA(isA<CloudAccountException>()
              .having((e) => e.message, 'message', contains('already has an account'))));
      await expectLater(
          account.signIn('ali@x.pk', 'wrong-pass'),
          throwsA(isA<CloudAccountException>()
              .having((e) => e.message, 'message', 'Sign-in failed. Check the email and password.')));
      auth.offline = true;
      await expectLater(
          account.signIn('ali@x.pk', 'secret123'),
          throwsA(isA<CloudAccountException>()
              .having((e) => e.message, 'message', contains('internet'))));
    });

    test('the cloud refusing (rules) becomes a plain message, not a crash', () async {
      await account.signUp(owner, 'secret123');
      auth.verify();
      requests.refuse = true;
      await expectLater(
          account.status(),
          throwsA(isA<CloudAccountException>()
              .having((e) => e.message, 'message', contains('online service'))));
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

/// Firebase Auth as the app sees it, in memory.
class FakeCloudAuth implements CloudAuth {
  final users = <String, ({String uid, String password, bool verified})>{};
  String? _email;
  Map<String, dynamic> claims = {};
  int sentLinks = 0;
  int tokenRefreshes = 0;
  bool offline = false;
  DateTime now = DateTime(2026, 12, 5, 10);
  var _next = 0;

  void verify() {
    final u = users[_email]!;
    users[_email!] = (uid: u.uid, password: u.password, verified: true);
  }

  void _net() {
    if (offline) throw const CloudAuthError(CloudAuthErrorKind.network);
  }

  @override
  CloudUser? get currentUser {
    final u = users[_email];
    return u == null ? null : CloudUser(uid: u.uid, email: _email!, emailVerified: u.verified);
  }

  @override
  Future<CloudUser> signUp(String email, String password) async {
    _net();
    if (users.containsKey(email)) throw const CloudAuthError(CloudAuthErrorKind.emailInUse);
    users[email] = (uid: 'u${++_next}', password: password, verified: false);
    _email = email;
    return currentUser!;
  }

  @override
  Future<CloudUser> signIn(String email, String password) async {
    _net();
    final u = users[email];
    if (u == null || u.password != password) throw const CloudAuthError(CloudAuthErrorKind.failed);
    _email = email;
    return currentUser!;
  }

  @override
  Future<void> sendVerificationLink() async {
    _net();
    sentLinks++;
  }

  @override
  Future<CloudUser?> reload() async {
    _net();
    return currentUser;
  }

  @override
  Future<Map<String, dynamic>> tokenClaims({bool refresh = false}) async {
    _net();
    if (refresh) tokenRefreshes++;
    return {...claims, 'email_verified': currentUser?.emailVerified ?? false};
  }

  @override
  Future<void> signOut() async => _email = null;
}

class MemoryTrialRequests implements TrialRequestStore {
  final docs = <String, Map<String, dynamic>>{};
  bool offline = false;
  bool refuse = false;

  @override
  Future<Map<String, dynamic>?> read(String uid) async {
    if (offline) throw const CloudAuthError(CloudAuthErrorKind.network);
    if (refuse) throw const CloudAuthError(CloudAuthErrorKind.refused, 'permission-denied');
    final d = docs[uid];
    return d == null ? null : Map.of(d);
  }

  @override
  Future<void> write(String uid, Map<String, dynamic> data) async {
    if (offline) throw const CloudAuthError(CloudAuthErrorKind.network);
    docs[uid] = Map.of(data);
  }
}
// Authored by: Moazzam Samoo
