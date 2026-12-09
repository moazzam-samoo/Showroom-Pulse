import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/features/cloud/data/firebase_cloud.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_account.dart';

void main() {
  test('Firebase Auth codes become the kinds the app shows', () {
    expect(FirebaseCloudAuth.kindFor('email-already-in-use'), CloudAuthErrorKind.emailInUse);
    expect(FirebaseCloudAuth.kindFor('network-request-failed'), CloudAuthErrorKind.network);
    expect(FirebaseCloudAuth.kindFor('weak-password'), CloudAuthErrorKind.weakPassword);
    expect(FirebaseCloudAuth.kindFor('invalid-email'), CloudAuthErrorKind.invalidEmail);
    expect(FirebaseCloudAuth.kindFor('too-many-requests'), CloudAuthErrorKind.tooManyRequests);
    // Windows hides which one it was (spike S3, Q7).
    for (final c in ['unknown-error', 'wrong-password', 'user-not-found', 'invalid-credential', 'user-disabled']) {
      expect(FirebaseCloudAuth.kindFor(c), CloudAuthErrorKind.failed, reason: c);
    }
    expect(FirebaseCloudAuth.kindFor('something-new'), CloudAuthErrorKind.other);
  });

  test('Firestore codes: no connection is told apart from the rest', () {
    expect(FirestoreTrialRequests.kindFor('unavailable'), CloudAuthErrorKind.network);
    expect(FirestoreTrialRequests.kindFor('deadline-exceeded'), CloudAuthErrorKind.network);
    expect(FirestoreTrialRequests.kindFor('permission-denied'), CloudAuthErrorKind.refused);
    expect(FirestoreTrialRequests.kindFor('internal'), CloudAuthErrorKind.other);
  });
}
// Authored by: Moazzam Samoo
