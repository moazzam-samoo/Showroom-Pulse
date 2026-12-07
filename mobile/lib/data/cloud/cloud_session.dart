import 'package:firebase_auth/firebase_auth.dart';

/// The phone's Firebase login: anonymous, made when it pairs (M1). Its uid
/// is the member id on the PC (`workspaces/<ws>/members/<uid>`).
class CloudSession {
  CloudSession([FirebaseAuth? auth]) : _auth = auth ?? FirebaseAuth.instance;
  final FirebaseAuth _auth;

  String? get uid => _auth.currentUser?.uid;

  /// Signs in anonymously if needed; returns the uid.
  Future<String> ensureSignedIn() async {
    final user = _auth.currentUser ?? (await _auth.signInAnonymously()).user;
    if (user == null) throw StateError('Anonymous sign-in gave no user');
    return user.uid;
  }

  /// The ID token for Firestore REST (showroom_firestore `IdTokenSource`).
  Future<String?> idToken({bool refresh = false}) async => _auth.currentUser?.getIdToken(refresh);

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
