import 'dart:convert';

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
    return storeWith(_owner(auth));
  }

  static SyncStore storeWith(IdTokenSource token, {http.Client? client}) =>
      FirestoreSyncStore(IdTokenClient(client ?? http.Client(), token: token), projectId: projectId);

  static IdTokenSource _owner([FirebaseAuth? auth]) {
    final a = auth ?? FirebaseAuth.instance;
    return ({bool refresh = false}) async => a.currentUser?.getIdToken(refresh);
  }

  /// `subscriptions/<ws>` for the signed-in owner. Over REST, not the
  /// Firestore plugin: on Windows the plugin keeps the token from before
  /// the approval (no `ws` claim), so the rules refuse it.
  static Future<Map<String, Object?>?> Function(String workspace) subscriptionReader([FirebaseAuth? auth]) =>
      subscriptionReaderWith(_owner(auth));

  static Future<Map<String, Object?>?> Function(String workspace) subscriptionReaderWith(IdTokenSource token,
          {http.Client? client}) =>
      (workspace) async {
        final c = IdTokenClient(client ?? http.Client(), token: token);
        try {
          final r = await c
              .get(Uri.parse('https://firestore.googleapis.com/v1/projects/$projectId/databases/(default)'
                  '/documents/subscriptions/$workspace'))
              .timeout(const Duration(seconds: 30));
          if (r.statusCode == 404) return null;
          if (r.statusCode != 200) throw FirestoreException(r.statusCode, r.body, 'read subscription');
          return FirestoreCodec.decodeFields((jsonDecode(r.body) as Map)['fields'] as Map<String, dynamic>?);
        } finally {
          c.close();
        }
      };
}
// Authored by: Moazzam Samoo
