import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:showroom_firestore/showroom_firestore.dart';
import 'package:showroom_sync/showroom_sync.dart';
import 'package:tahir_showroom/firebase_options.dart';

import '../domain/cloud_account.dart';
import '../domain/payment_proof.dart';
import '../domain/phone_pairing.dart';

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

  /// Heartbeat and status on `workspaces/<ws>` for the phone (plan Task 1b).
  static WorkspaceStatusWriter statusWriter([FirebaseAuth? auth]) =>
      FirestoreSyncStore(IdTokenClient(http.Client(), token: _owner(auth)), projectId: projectId);

  static IdTokenSource _owner([FirebaseAuth? auth]) {
    final a = auth ?? FirebaseAuth.instance;
    return ({bool refresh = false}) async =>
        (await signedInUser(() => a.currentUser, a.authStateChanges()))?.getIdToken(refresh);
  }

  /// The signed-in user. At start Firebase on Windows brings the saved
  /// login back a moment after the app asks, so a missing one is waited
  /// for (at most [wait]) before the call counts as not signed in.
  static Future<T?> signedInUser<T>(T? Function() current, Stream<T?> changes,
      {Duration wait = const Duration(seconds: 10)}) async {
    final now = current();
    if (now != null) return now;
    try {
      return await changes.firstWhere((u) => u != null).timeout(wait);
    } on TimeoutException {
      return current();
    } on StateError {
      return current(); // the stream ended
    }
  }

  /// `subscriptions/<ws>` for the signed-in owner. Over REST, not the
  /// Firestore plugin: on Windows the plugin keeps the token from before
  /// the approval (no `ws` claim), so the rules refuse it.
  static Future<Map<String, Object?>?> Function(String workspace) subscriptionReader([FirebaseAuth? auth]) {
    final a = auth ?? FirebaseAuth.instance;
    return subscriptionReaderWith(_owner(auth), ownRequest: () async {
      final uid = a.currentUser?.uid;
      return uid == null ? null : trialRequests(auth).read(uid);
    });
  }

  /// [ownRequest]: the owner's own `trial_requests/<uid>`. Once the online
  /// copy is deleted the login has no workspace and the subscription is
  /// refused; the request (closed by the License Manager) tells it, and it
  /// comes back as a deleted subscription.
  static Future<Map<String, Object?>?> Function(String workspace) subscriptionReaderWith(IdTokenSource token,
          {http.Client? client, Future<Map<String, Object?>?> Function()? ownRequest}) =>
      (workspace) async {
        final c = IdTokenClient(client ?? http.Client(), token: token);
        try {
          final r = await c
              .get(Uri.parse('https://firestore.googleapis.com/v1/projects/$projectId/databases/(default)'
                  '/documents/subscriptions/$workspace'))
              .timeout(const Duration(seconds: 30));
          if (r.statusCode == 404) return null;
          if (r.statusCode == 403 && ownRequest != null) {
            final req = await ownRequest();
            if (req?['status'] == 'closed' && req?['workspace'] == workspace) {
              final on = '${req?['deletedOn'] ?? ''}';
              return {'deletedAt': on, 'trialEndsAt': on, 'deleteAt': on, 'planName': ''};
            }
          }
          if (r.statusCode != 200) throw FirestoreException(r.statusCode, r.body, 'read subscription');
          return FirestoreCodec.decodeFields((jsonDecode(r.body) as Map)['fields'] as Map<String, dynamic>?);
        } finally {
          c.close();
        }
      };

  static String get _docs => 'projects/$projectId/databases/(default)/documents';

  /// `payment_proofs/<ws>` for the signed-in owner, over REST (same reason).
  static PaymentProofStore paymentProofs([FirebaseAuth? auth]) => paymentProofsWith(_owner(auth));

  static PaymentProofStore paymentProofsWith(IdTokenSource token, {http.Client? client}) =>
      _RestPaymentProofs(token, client);

  /// `pairings/<code>` and `workspaces/<ws>/members` (screen 4), over REST.
  static PairingStore pairings([FirebaseAuth? auth]) => pairingsWith(_owner(auth));

  static PairingStore pairingsWith(IdTokenSource token, {http.Client? client}) => _RestPairings(token, client);

  /// `trial_requests/<uid>` for the signed-in owner, over REST: on Windows
  /// the Firestore plugin did not pick up a login made in the same session
  /// and was refused (found in the manual test, 2026-12-06).
  static TrialRequestStore trialRequests([FirebaseAuth? auth]) => trialRequestsWith(_owner(auth));

  static TrialRequestStore trialRequestsWith(IdTokenSource token, {http.Client? client}) =>
      _RestTrialRequests(token, client);
}

class _RestTrialRequests implements TrialRequestStore {
  _RestTrialRequests(this.token, this.client);
  final IdTokenSource token;
  final http.Client? client;

  static const _base = 'https://firestore.googleapis.com/v1';

  /// Errors in the words of the wizard ([CloudAuthError]), like the plugin's.
  Future<T> _call<T>(String what, Future<T> Function(IdTokenClient c) f) async {
    final c = IdTokenClient(client ?? http.Client(), token: token);
    try {
      return await f(c).timeout(const Duration(seconds: 30));
    } on FirestoreException catch (e) {
      final kind = e.status == 401 || e.status == 403
          ? CloudAuthErrorKind.refused
          : e.status >= 500
              ? CloudAuthErrorKind.network
              : CloudAuthErrorKind.other;
      throw CloudAuthError(kind, '$what: ${e.status}');
    } on http.ClientException catch (e) {
      throw CloudAuthError(CloudAuthErrorKind.network, e.message);
    } on SocketException catch (e) {
      throw CloudAuthError(CloudAuthErrorKind.network, e.message);
    } on TimeoutException {
      throw const CloudAuthError(CloudAuthErrorKind.network);
    } finally {
      c.close();
    }
  }

  @override
  Future<Map<String, dynamic>?> read(String uid) => _call('read trial request', (c) async {
        final r = await c.get(Uri.parse('$_base/${CloudConnection._docs}/trial_requests/$uid'));
        if (r.statusCode == 404) return null;
        if (r.statusCode != 200) throw FirestoreException(r.statusCode, r.body, 'read trial request');
        return FirestoreCodec.decodeFields((jsonDecode(r.body) as Map)['fields'] as Map<String, dynamic>?)
            .cast<String, dynamic>();
      });

  /// One commit, the server's time as `createdAt` (the rules check it).
  @override
  Future<void> write(String uid, Map<String, dynamic> data) => _call('send trial request', (c) async {
        final r = await c.post(
          Uri.parse('$_base/${CloudConnection._docs}:commit'),
          headers: {'content-type': 'application/json'},
          body: jsonEncode({
            'writes': [
              {
                'update': {
                  'name': '${CloudConnection._docs}/trial_requests/$uid',
                  'fields': FirestoreCodec.encodeFields(Map<String, Object?>.of(data)..remove('createdAt')),
                },
                'updateTransforms': [
                  {'fieldPath': 'createdAt', 'setToServerValue': 'REQUEST_TIME'}
                ],
              }
            ],
          }),
        );
        if (r.statusCode != 200) throw FirestoreException(r.statusCode, r.body, 'send trial request');
      });
}

class _RestPairings implements PairingStore {
  _RestPairings(this.token, this.client);
  final IdTokenSource token;
  final http.Client? client;

  static const _base = 'https://firestore.googleapis.com/v1';
  static String get _docs => CloudConnection._docs;

  Future<T> _call<T>(Future<T> Function(IdTokenClient c) f) async {
    final c = IdTokenClient(client ?? http.Client(), token: token);
    try {
      return await f(c).timeout(const Duration(seconds: 30));
    } finally {
      c.close();
    }
  }

  Future<http.Response> _commit(IdTokenClient c, List<Map<String, Object?>> writes) => c.post(
        Uri.parse('$_base/$_docs:commit'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'writes': writes}),
      );

  static Map<String, Object?> _set(String path, Map<String, Object?> fields,
          {List<String> serverTime = const [], bool? exists, bool mask = false}) =>
      {
        'update': {'name': '$_docs/$path', 'fields': FirestoreCodec.encodeFields(fields)},
        if (mask) 'updateMask': {'fieldPaths': fields.keys.toList()},
        if (exists != null) 'currentDocument': {'exists': exists},
        if (serverTime.isNotEmpty)
          'updateTransforms': [
            for (final f in serverTime) {'fieldPath': f, 'setToServerValue': 'REQUEST_TIME'}
          ],
      };

  static void _ok(http.Response r, String what) {
    if (r.statusCode != 200) throw FirestoreException(r.statusCode, r.body, what);
  }

  @override
  Future<bool> create(String code, {required String workspace, required String showroom}) => _call((c) async {
        final r = await _commit(c, [
          _set('pairings/$code', {'ws': workspace, 'showroom': showroom, 'status': 'waiting'},
              serverTime: ['createdAt'], exists: false),
        ]);
        // Taken: it exists (precondition), or the rules see it as another
        // showroom's pairing.
        if (r.statusCode == 400 || r.statusCode == 403 || r.statusCode == 409) return false;
        _ok(r, 'create pairing');
        return true;
      });

  @override
  Future<PairingState?> read(String code) => _call((c) async {
        final r = await c.get(Uri.parse('$_base/$_docs/pairings/$code'));
        if (r.statusCode == 404) return null;
        _ok(r, 'read pairing');
        return PairingState.fromDoc(
            FirestoreCodec.decodeFields((jsonDecode(r.body) as Map)['fields'] as Map<String, dynamic>?));
      });

  @override
  Future<void> allow(String code,
          {required String workspace,
          required String phoneUid,
          required String phoneName,
          String phoneId = '',
          List<String> replaces = const []}) =>
      _call((c) async {
        final r = await _commit(c, [
          for (final old in replaces)
            _set('workspaces/$workspace/members/$old', {'status': 'revoked'}, mask: true),
          _set(
              'workspaces/$workspace/members/$phoneUid',
              {
                'name': phoneName,
                'role': 'ownerPhone',
                'status': 'active',
                'code': code,
                if (phoneId.isNotEmpty) 'phoneId': phoneId,
              },
              serverTime: ['pairedAt'],
              exists: false),
          _set('pairings/$code', {'status': 'paired'}, mask: true),
        ]);
        _ok(r, 'allow phone');
      });

  @override
  Future<void> deny(String code) => _call((c) async {
        _ok(
            await _commit(c, [
              _set('pairings/$code', {'status': 'denied'}, mask: true)
            ]),
            'deny phone');
      });

  @override
  Future<void> remove(String code) => _call((c) async {
        final r = await c.delete(Uri.parse('$_base/$_docs/pairings/$code'));
        if (r.statusCode != 404) _ok(r, 'remove pairing');
      });

  @override
  Future<List<PairedPhone>> phones(String workspace) => _call((c) async {
        final r = await c.get(Uri.parse('$_base/$_docs/workspaces/$workspace/members?pageSize=100'));
        _ok(r, 'list phones');
        final docs = ((jsonDecode(r.body) as Map)['documents'] as List?) ?? const [];
        return [
          for (final d in docs.cast<Map<String, dynamic>>())
            PairedPhone.fromDoc((d['name'] as String).split('/').last,
                FirestoreCodec.decodeFields(d['fields'] as Map<String, dynamic>?)),
        ];
      });

  @override
  Future<void> revoke(String workspace, String phoneUid) => _call((c) async {
        _ok(
            await _commit(c, [
              _set('workspaces/$workspace/members/$phoneUid', {'status': 'revoked'}, mask: true)
            ]),
            'revoke phone');
      });
}

class _RestPaymentProofs implements PaymentProofStore {
  _RestPaymentProofs(this.token, this.client);
  final IdTokenSource token;
  final http.Client? client;

  Future<T> _call<T>(Future<T> Function(IdTokenClient c) f) async {
    final c = IdTokenClient(client ?? http.Client(), token: token);
    try {
      return await f(c).timeout(const Duration(seconds: 60));
    } finally {
      c.close();
    }
  }

  static const _base = 'https://firestore.googleapis.com/v1';

  @override
  Future<ProofState?> read(String workspace) => _call((c) async {
        final r = await c.get(Uri.parse('$_base/${CloudConnection._docs}/payment_proofs/$workspace'));
        if (r.statusCode == 404) return null;
        if (r.statusCode != 200) throw FirestoreException(r.statusCode, r.body, 'read payment proof');
        return ProofState.fromDoc(
            FirestoreCodec.decodeFields((jsonDecode(r.body) as Map)['fields'] as Map<String, dynamic>?));
      });

  /// One commit: the proof, with the server's time as `sentAt`.
  @override
  Future<void> send(String workspace, PaymentProof proof) => _call((c) async {
        final r = await c.post(
          Uri.parse('$_base/${CloudConnection._docs}:commit'),
          headers: {'content-type': 'application/json'},
          body: jsonEncode({
            'writes': [
              {
                'update': {
                  'name': '${CloudConnection._docs}/payment_proofs/$workspace',
                  'fields': FirestoreCodec.encodeFields(proof.toFields()),
                },
                'updateTransforms': [
                  {'fieldPath': 'sentAt', 'setToServerValue': 'REQUEST_TIME'}
                ],
              }
            ],
          }),
        );
        if (r.statusCode != 200) throw FirestoreException(r.statusCode, r.body, 'send payment proof');
      });
}
// Authored by: Moazzam Samoo
