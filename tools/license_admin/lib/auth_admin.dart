import 'dart:convert';

import 'package:http/http.dart' as http;

/// What a signed-in device may do in a workspace. Read by the Firestore
/// rules from the ID token (`request.auth.token.role`).
enum SyncRole {
  /// The branch PC: decides commands and publishes records.
  authority,

  /// Any other device: reads records, sends commands.
  member,
}

/// Custom claims put on a Firebase Auth user so the rules know its
/// workspace, branch, role and device without reading any document.
class SyncClaims {
  const SyncClaims({required this.ws, required this.branch, required this.role, required this.device});

  final String ws;
  final String branch;
  final SyncRole role;
  final String device;

  Map<String, String> toJson() => {'ws': ws, 'branch': branch, 'role': role.name, 'device': device};
}

/// The Website Admin role (claims `websitePublisher` / `websiteEditor`, read by
/// firebase/firestore.rules). Publisher publishes and withdraws; editor only drafts.
enum WebsiteRole { publisher, editor, none }

class AuthAdminException implements Exception {
  const AuthAdminException(this.status, this.body);
  final int status;
  final String body;

  /// Authentication was never started in the Firebase console.
  bool get notSetUp => body.contains('CONFIGURATION_NOT_FOUND');

  @override
  String toString() => notSetUp
      ? 'Firebase Authentication is not set up. Firebase console → Authentication → Get started, '
          'then enable Email/Password.'
      : 'Firebase Auth refused ($status): $body';
}

/// A Firebase Auth user as the License Manager needs it.
class AuthUser {
  const AuthUser({required this.uid, required this.email, required this.emailVerified});
  final String uid;
  final String email;
  final bool emailVerified;
}

/// The Auth admin calls the trial approval needs (fake in tests).
abstract interface class AuthUsers {
  Future<AuthUser?> user(String uid);

  /// Replaces the user's claims; null removes them (no workspace access).
  Future<void> setClaims(String uid, SyncClaims? claims);
  Future<void> deleteUser(String uid);
}

/// In-memory [AuthUsers] for tests.
class MemoryAuthUsers implements AuthUsers {
  final users = <String, AuthUser>{};
  final claims = <String, Map<String, String>>{};

  void add(String uid, String email, {bool verified = true}) =>
      users[uid] = AuthUser(uid: uid, email: email, emailVerified: verified);

  @override
  Future<AuthUser?> user(String uid) async => users[uid];

  @override
  Future<void> setClaims(String uid, SyncClaims? c) async => claims[uid] = c?.toJson() ?? {};

  @override
  Future<void> deleteUser(String uid) async {
    users.remove(uid);
    claims.remove(uid);
  }
}

/// Firebase Auth admin calls (Identity Toolkit REST) with an authenticated
/// service-account client (scope cloud-platform). Developer tools only: never shipped.
class AuthAdmin implements AuthUsers {
  AuthAdmin(this._client, {required this.projectId});

  final http.Client _client;
  final String projectId;

  Future<Map<String, dynamic>> _post(String verb, Map<String, Object?> body) async {
    final r = await _client.post(
      Uri.parse('https://identitytoolkit.googleapis.com/v1/projects/$projectId/accounts$verb'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode(body),
    );
    if (r.statusCode != 200) throw AuthAdminException(r.statusCode, r.body);
    return jsonDecode(r.body) as Map<String, dynamic>;
  }

  /// Creates an email/password user; returns its uid.
  Future<String> createUser(String email, String password) async =>
      (await _post('', {'email': email, 'password': password, 'emailVerified': true}))['localId'] as String;

  /// Replaces the user's custom claims (null removes them). A signed-in
  /// device sees them after its next token refresh (at most one hour, or at
  /// once with a forced refresh).
  @override
  Future<void> setClaims(String uid, SyncClaims? claims) =>
      _post(':update', {'localId': uid, 'customAttributes': jsonEncode(claims?.toJson() ?? {})});

  @override
  Future<AuthUser?> user(String uid) async {
    final users = (await _post(':lookup', {'localId': [uid]}))['users'] as List?;
    if (users == null || users.isEmpty) return null;
    final u = users.first as Map<String, dynamic>;
    return AuthUser(
        uid: u['localId'] as String, email: u['email'] as String? ?? '', emailVerified: u['emailVerified'] == true);
  }

  /// The user with this email, or null.
  Future<AuthUser?> userByEmail(String email) async {
    final users = (await _post(':lookup', {
      'email': [email.trim()]
    }))['users'] as List?;
    if (users == null || users.isEmpty) return null;
    final u = users.first as Map<String, dynamic>;
    return AuthUser(
        uid: u['localId'] as String, email: u['email'] as String? ?? '', emailVerified: u['emailVerified'] == true);
  }

  /// Gives (or removes) the Website Admin role and keeps the user's other claims.
  /// A showroom owner's login (workspace claims) is refused: [setClaims] replaces
  /// all claims at the next approval, so the website role needs its own account.
  Future<void> setWebsiteRole(String uid, WebsiteRole role) async {
    final users = (await _post(':lookup', {
      'localId': [uid]
    }))['users'] as List?;
    if (users == null || users.isEmpty) throw StateError('No Firebase user $uid.');
    final raw = (users.first as Map<String, dynamic>)['customAttributes'] as String?;
    final claims = raw == null || raw.isEmpty ? <String, dynamic>{} : jsonDecode(raw) as Map<String, dynamic>;
    if (claims.containsKey('ws')) {
      throw StateError('This is a showroom owner login. Use a separate email for the Website Admin.');
    }
    claims
      ..remove('websitePublisher')
      ..remove('websiteEditor');
    if (role == WebsiteRole.publisher) claims['websitePublisher'] = true;
    if (role == WebsiteRole.editor) claims['websiteEditor'] = true;
    await _post(':update', {'localId': uid, 'customAttributes': jsonEncode(claims)});
  }

  /// Marks the email verified, as the link click would (live simulations).
  Future<void> markEmailVerified(String uid) => _post(':update', {'localId': uid, 'emailVerified': true});

  @override
  Future<void> deleteUser(String uid) async {
    try {
      await _post(':delete', {'localId': uid});
    } on AuthAdminException catch (error) {
      if (!error.body.contains('USER_NOT_FOUND')) rethrow;
    }
  }
}
// Authored by: Moazzam Samoo
