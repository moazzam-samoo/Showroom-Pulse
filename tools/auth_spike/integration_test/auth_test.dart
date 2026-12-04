import 'package:auth_spike/main.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// Q7 on the real project, in the Windows build:
///   flutter test integration_test -d windows
///     --dart-define=EMAIL=... --dart-define=PASSWORD=... [--dart-define=PHASE=2]
/// PHASE=1 (default) signs in and stays signed in; PHASE=2 (a fresh
/// process) checks the session survived the restart, then signs out.
/// The test user is made and deleted by tools/sync_spike/bin/auth_user.dart.
const email = String.fromEnvironment('EMAIL');
const password = String.fromEnvironment('PASSWORD');
const phase = int.fromEnvironment('PHASE', defaultValue: 1);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initFirebase);

  test('Firebase Auth is reachable from Windows', () async {
    // Unknown user: the server must answer with a real auth error. Before
    // Authentication is set up in the console it answers
    // "unknown-error / An internal error has occurred".
    await expectLater(
      FirebaseAuth.instance.signInWithEmailAndPassword(email: 'nobody@example.invalid', password: 'x-123456'),
      throwsA(isA<FirebaseAuthException>().having(
          (e) => '${e.code} ${e.message}', 'code', isNot(anyOf(contains('unknown'), contains('internal'))))),
    );
  });

  test('a wrong password is refused', () async {
    await expectLater(
      FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: '$password-wrong'),
      throwsA(isA<FirebaseAuthException>()),
    );
  }, skip: email.isEmpty || phase != 1);

  test('sign in gives an ID token with the workspace claims', () async {
    final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: password);
    expect(cred.user!.uid, isNotEmpty);
    final token = await cred.user!.getIdTokenResult(true);
    expect(token.token, isNotEmpty);
    expect(token.claims?['ws'], 'ws-auth-spike');
    expect(token.claims?['branch'], 'SDR');
    expect(token.claims?['role'], 'authority');
  }, skip: email.isEmpty || phase != 1);

  test('the session survives an app restart, and sign-out ends it', () async {
    final user = await FirebaseAuth.instance.authStateChanges().first;
    expect(user?.email, email);
    expect(await user!.getIdToken(), isNotEmpty);
    await FirebaseAuth.instance.signOut();
    expect(FirebaseAuth.instance.currentUser, isNull);
  }, skip: email.isEmpty || phase != 2);
}
// Authored by: Moazzam Samoo
