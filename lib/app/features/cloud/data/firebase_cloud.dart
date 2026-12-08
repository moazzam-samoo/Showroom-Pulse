import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../domain/cloud_account.dart';
import '../domain/cloud_offer.dart';

const _timeout = Duration(seconds: 15);

/// [CloudAuth] over the `firebase_auth` plugin (works on Windows, spike S3
/// Q7). The session is kept by Firebase, so the owner signs in once.
class FirebaseCloudAuth implements CloudAuth {
  FirebaseCloudAuth([FirebaseAuth? auth]) : _auth = auth ?? FirebaseAuth.instance;
  final FirebaseAuth _auth;

  static CloudAuthErrorKind kindFor(String code) => switch (code) {
        'email-already-in-use' => CloudAuthErrorKind.emailInUse,
        'network-request-failed' => CloudAuthErrorKind.network,
        'weak-password' => CloudAuthErrorKind.weakPassword,
        'invalid-email' => CloudAuthErrorKind.invalidEmail,
        'too-many-requests' => CloudAuthErrorKind.tooManyRequests,
        'unknown-error' ||
        'wrong-password' ||
        'user-not-found' ||
        'invalid-credential' ||
        'user-disabled' =>
          CloudAuthErrorKind.failed,
        _ => CloudAuthErrorKind.other,
      };

  Future<T> _run<T>(Future<T> Function() f) async {
    try {
      return await f().timeout(_timeout);
    } on FirebaseAuthException catch (e) {
      throw CloudAuthError(kindFor(e.code), e.message ?? '', e.code);
    } on TimeoutException {
      throw const CloudAuthError(CloudAuthErrorKind.network);
    }
  }

  CloudUser? _user(User? u) =>
      u == null ? null : CloudUser(uid: u.uid, email: u.email ?? '', emailVerified: u.emailVerified);

  @override
  CloudUser? get currentUser => _user(_auth.currentUser);

  @override
  Future<CloudUser> signUp(String email, String password) =>
      _run(() async => _user((await _auth.createUserWithEmailAndPassword(email: email, password: password)).user)!);

  @override
  Future<CloudUser> signIn(String email, String password) =>
      _run(() async => _user((await _auth.signInWithEmailAndPassword(email: email, password: password)).user)!);

  @override
  Future<void> sendVerificationLink() => _run(() async => _auth.currentUser?.sendEmailVerification());

  @override
  Future<CloudUser?> reload() async {
    try {
      return await _run(() async {
        await _auth.currentUser?.reload();
        return _user(_auth.currentUser);
      });
    } on CloudAuthError catch (e) {
      // Firebase says the saved login is gone (deleted or disabled online).
      if (_gone.contains(e.code)) throw CloudAuthError(CloudAuthErrorKind.loginGone, '', e.code);
      rethrow;
    }
  }

  static const _gone = {'user-not-found', 'user-disabled', 'user-token-expired', 'invalid-user-token'};

  @override
  Future<Map<String, dynamic>> tokenClaims({bool refresh = false}) => _run(() async {
        final token = await _auth.currentUser?.getIdToken(refresh);
        return token == null ? <String, dynamic>{} : CloudAccount.tokenClaims(token);
      });

  @override
  Future<void> signOut() => _auth.signOut();
}

/// [TrialRequestStore] over `cloud_firestore`; the security rules let a
/// login read and write only its own request (plan §4.6).
class FirestoreTrialRequests implements TrialRequestStore {
  FirestoreTrialRequests([FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;
  final FirebaseFirestore _db;

  static CloudAuthErrorKind kindFor(String code) => switch (code) {
        'unavailable' || 'deadline-exceeded' => CloudAuthErrorKind.network,
        'permission-denied' || 'unauthenticated' => CloudAuthErrorKind.refused,
        _ => CloudAuthErrorKind.other,
      };

  DocumentReference<Map<String, dynamic>> _doc(String uid) => _db.collection('trial_requests').doc(uid);

  Future<T> _run<T>(Future<T> Function() f) async {
    try {
      // An offline write waits for the server forever; stop it here.
      return await f().timeout(_timeout);
    } on FirebaseException catch (e) {
      throw CloudAuthError(kindFor(e.code), e.message ?? '');
    } on TimeoutException {
      throw const CloudAuthError(CloudAuthErrorKind.network);
    }
  }

  @override
  Future<Map<String, dynamic>?> read(String uid) => _run(() async => (await _doc(uid).get()).data());

  @override
  Future<void> write(String uid, Map<String, dynamic> data) =>
      _run(() => _doc(uid).set({...data, 'createdAt': FieldValue.serverTimestamp()}));
}

/// The free trial length the developer set (`billing/config.trialDays`,
/// readable by any signed-in login). Null when it is not set.
Future<int?> cloudTrialDays([FirebaseFirestore? db]) async {
  final d = await (db ?? FirebaseFirestore.instance).doc('billing/config').get().timeout(_timeout);
  final v = d.data()?['trialDays'];
  return v is int ? v : null;
}

/// `plans/*` and `billing/config` for the Upgrade card. Readable without
/// signing in (firebase/firestore.rules): the card shows before Go Online.
class FirestorePlanSource implements PlanSource {
  FirestorePlanSource([FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;
  final FirebaseFirestore _db;

  @override
  Future<Map<String, Map<String, Object?>>> plans() async {
    final q = await _db.collection('plans').get().timeout(_timeout);
    return {for (final d in q.docs) d.id: _plain(d.data())};
  }

  @override
  Future<Map<String, Object?>?> config() async {
    final d = await _db.doc('billing/config').get().timeout(_timeout);
    final data = d.data();
    return data == null ? null : _plain(data);
  }

  /// Timestamps become DateTime, like the License Manager's codec.
  static Map<String, Object?> _plain(Map<String, dynamic> m) =>
      {for (final e in m.entries) e.key: e.value is Timestamp ? (e.value as Timestamp).toDate() : e.value};
}
// Authored by: Moazzam Samoo
