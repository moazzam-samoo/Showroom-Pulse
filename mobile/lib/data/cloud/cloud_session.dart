import 'package:firebase_auth/firebase_auth.dart';
import 'package:showroom_sync/showroom_sync.dart';

import 'pairing_client.dart';

/// The phone's Firebase login: anonymous, made when it pairs (M1). Its uid
/// is the member id on the PC (`workspaces/<ws>/members/<uid>`).
class CloudSession implements PhoneLogin {
  CloudSession([FirebaseAuth? auth]) : _auth = auth ?? FirebaseAuth.instance;
  final FirebaseAuth _auth;

  @override
  String? get uid => _auth.currentUser?.uid;

  @override
  Future<String?> restore() async {
    final now = _auth.currentUser;
    if (now != null) return now.uid;
    try {
      final user = await _auth.authStateChanges().first.timeout(const Duration(seconds: 5));
      return user?.uid;
    } catch (_) {
      return _auth.currentUser?.uid;
    }
  }

  /// Signs in anonymously if needed; returns the uid.
  @override
  Future<String> ensureSignedIn() async {
    final user = _auth.currentUser ?? (await _auth.signInAnonymously()).user;
    if (user == null) throw StateError('Anonymous sign-in gave no user');
    return user.uid;
  }

  /// A new anonymous login for a new pairing. The old one is deleted; if
  /// Firebase refuses (offline, an old login), it is signed out instead.
  @override
  Future<String> signInFresh() async {
    await deleteLogin();
    final User? user;
    try {
      user = (await _auth.signInAnonymously()).user;
    } on FirebaseAuthException catch (e) {
      // No connection is "offline" for the screens, like Firestore's.
      if (e.code == 'network-request-failed') throw SyncNetworkException('sign-in: ${e.code}');
      rethrow;
    }
    if (user == null) throw StateError('Anonymous sign-in gave no user');
    return user.uid;
  }

  /// The ID token for Firestore REST (showroom_firestore `IdTokenSource`).
  Future<String?> idToken({bool refresh = false}) async => _auth.currentUser?.getIdToken(refresh);

  Future<void> signOut() => _auth.signOut();

  /// Deletes the anonymous login (M8). If Firebase refuses (offline, an old
  /// login), it signs out instead.
  Future<void> deleteLogin() async {
    try {
      await _auth.currentUser?.delete();
    } catch (_) {
      // The login is useless without this phone's data; signing out is enough.
    }
    await _auth.signOut();
  }
}
// Authored by: Moazzam Samoo
