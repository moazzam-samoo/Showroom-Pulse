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

/// Firebase Auth admin calls (Identity Toolkit REST) with an authenticated
/// service-account client. Developer tools only: never shipped.
class AuthAdmin {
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

  /// Replaces the user's custom claims. A signed-in device sees them after
  /// its next token refresh (at most one hour, or at once with a forced refresh).
  Future<void> setClaims(String uid, SyncClaims claims) =>
      _post(':update', {'localId': uid, 'customAttributes': jsonEncode(claims.toJson())});

  Future<void> deleteUser(String uid) => _post(':delete', {'localId': uid});
}
// Authored by: Moazzam Samoo
