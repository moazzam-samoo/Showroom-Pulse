import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sync_spike/auth_admin.dart';
import 'package:test/test.dart';

/// AuthAdmin (Identity Toolkit over REST) without the network.
void main() {
  late List<http.Request> log;
  AuthAdmin admin(String reply, {int status = 200}) {
    log = [];
    return AuthAdmin(
        MockClient((r) async {
          log.add(r);
          return http.Response(reply, status);
        }),
        projectId: 'p');
  }

  test('creates a user and returns its uid', () async {
    final a = admin('{"localId":"u1","email":"x@y.z"}');
    expect(await a.createUser('x@y.z', 'secret-123'), 'u1');
    expect(log.single.url.toString(), 'https://identitytoolkit.googleapis.com/v1/projects/p/accounts');
    expect(jsonDecode(log.single.body), {'email': 'x@y.z', 'password': 'secret-123', 'emailVerified': true});
  });

  test('workspace claims are sent as customAttributes JSON', () async {
    final a = admin('{"localId":"u1"}');
    await a.setClaims('u1', const SyncClaims(ws: 'ws-1', branch: 'SDR', role: SyncRole.authority, device: 'PC-A'));
    expect(log.single.url.path, '/v1/projects/p/accounts:update');
    final body = jsonDecode(log.single.body) as Map<String, dynamic>;
    expect(body['localId'], 'u1');
    expect(jsonDecode(body['customAttributes'] as String),
        {'ws': 'ws-1', 'branch': 'SDR', 'role': 'authority', 'device': 'PC-A'});
  });

  test('a member claim has no branch-authority role', () {
    expect(const SyncClaims(ws: 'w', branch: 'SDR', role: SyncRole.member, device: 'PH-1').toJson()['role'],
        'member');
  });

  test('deletes a user', () async {
    final a = admin('{}');
    await a.deleteUser('u1');
    expect(log.single.url.path, '/v1/projects/p/accounts:delete');
    expect(jsonDecode(log.single.body), {'localId': 'u1'});
  });

  test('Auth not set up in the console is reported plainly', () async {
    final a = admin('{"error":{"code":400,"message":"CONFIGURATION_NOT_FOUND"}}', status: 400);
    await expectLater(
        a.createUser('x@y.z', 'secret-123'),
        throwsA(isA<AuthAdminException>()
            .having((e) => e.notSetUp, 'notSetUp', isTrue)
            .having((e) => '$e', 'text', contains('Authentication → Get started'))));
  });
}
// Authored by: Moazzam Samoo
