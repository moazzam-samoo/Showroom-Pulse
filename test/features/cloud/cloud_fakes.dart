import 'package:tahir_showroom/app/features/cloud/domain/cloud_account.dart';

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

  /// The login was deleted (License Manager or Firebase console).
  bool loginGone = false;

  @override
  Future<CloudUser?> reload() async {
    _net();
    if (loginGone) throw const CloudAuthError(CloudAuthErrorKind.loginGone);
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
