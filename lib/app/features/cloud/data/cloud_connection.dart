import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:showroom_firestore/showroom_firestore.dart';
import 'package:showroom_sync/showroom_sync.dart';
import 'package:tahir_showroom/firebase_options.dart';

/// The cloud copy as this PC reaches it: Firestore over REST (the store
/// proven in spike S3), called as the signed-in owner so the security
/// rules decide what it may read and write.
abstract final class CloudConnection {
  static String get projectId => DefaultFirebaseOptions.windows.projectId;

  /// The store for the signed-in Firebase user.
  static SyncStore store([FirebaseAuth? auth]) {
    final a = auth ?? FirebaseAuth.instance;
    return storeWith(({bool refresh = false}) async => a.currentUser?.getIdToken(refresh));
  }

  static SyncStore storeWith(IdTokenSource token, {http.Client? client}) =>
      FirestoreSyncStore(IdTokenClient(client ?? http.Client(), token: token), projectId: projectId);
}
// Authored by: Moazzam Samoo
