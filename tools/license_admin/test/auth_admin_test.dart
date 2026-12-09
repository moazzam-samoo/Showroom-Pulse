import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:license_admin/auth_admin.dart';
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

  test('marks an email verified (simulations: the link click)', () async {
    final a = admin('{"localId":"u1"}');
    await a.markEmailVerified('u1');
    expect(log.single.url.path, '/v1/projects/p/accounts:update');
    expect(jsonDecode(log.single.body), {'localId': 'u1', 'emailVerified': true});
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

  test('looks up a user: email and whether it is verified', () async {
    final a = admin('{"users":[{"localId":"u1","email":"ali@x.pk","emailVerified":true}]}');
    final u = await a.user('u1');
    expect((u!.uid, u.email, u.emailVerified), ('u1', 'ali@x.pk', true));
    expect(log.single.url.path, '/v1/projects/p/accounts:lookup');
    expect(jsonDecode(log.single.body), {'localId': ['u1']});
  });

  test('an unknown user is null', () async {
    expect(await admin('{}').user('nope'), isNull);
  });

  test('clearing the claims sends an empty object', () async {
    final a = admin('{"localId":"u1"}');
    await a.setClaims('u1', null);
    expect(jsonDecode((jsonDecode(log.single.body) as Map)['customAttributes'] as String), <String, Object?>{});
  });

  test('the memory version keeps users and claims for tests', () async {
    final m = MemoryAuthUsers()..add('u1', 'a@x.pk', verified: false);
    expect((await m.user('u1'))!.emailVerified, isFalse);
    await m.setClaims('u1', const SyncClaims(ws: 'ws-1', branch: 'B', role: SyncRole.authority, device: 'PC'));
    expect(m.claims['u1']!['ws'], 'ws-1');
    await m.setClaims('u1', null);
    expect(m.claims['u1'], isEmpty);
  });

  group('Website Admin role (websitePublisher / websiteEditor claims)', () {
    AuthAdmin withUsers(List<Map<String, Object?>> users) {
      log = [];
      return AuthAdmin(
          MockClient((r) async {
            log.add(r);
            if (r.url.path.endsWith(':lookup')) return http.Response(jsonEncode({'users': users}), 200);
            return http.Response('{"localId":"u1"}', 200);
          }),
          projectId: 'p');
    }

    test('finds a user by email', () async {
      final a = withUsers([
        {'localId': 'u1', 'email': 'dev@example.com', 'emailVerified': true}
      ]);
      final u = await a.userByEmail('dev@example.com');
      expect(u!.uid, 'u1');
      expect(jsonDecode(log.single.body), {
        'email': ['dev@example.com']
      });
    });

    test('publisher role keeps other claims and replaces the old website role', () async {
      final a = withUsers([
        {'localId': 'u1', 'email': 'dev@example.com', 'customAttributes': '{"websiteEditor":true,"note":"x"}'}
      ]);
      await a.setWebsiteRole('u1', WebsiteRole.publisher);
      final update = log.last;
      expect(update.url.path, '/v1/projects/p/accounts:update');
      expect(jsonDecode((jsonDecode(update.body) as Map)['customAttributes'] as String),
          {'note': 'x', 'websitePublisher': true});
    });

    test('none removes the website role only', () async {
      final a = withUsers([
        {'localId': 'u1', 'customAttributes': '{"websitePublisher":true,"note":"x"}'}
      ]);
      await a.setWebsiteRole('u1', WebsiteRole.none);
      expect(jsonDecode((jsonDecode(log.last.body) as Map)['customAttributes'] as String), {'note': 'x'});
    });

    test('a showroom owner login (workspace claims) is refused: website admin uses its own account', () async {
      final a = withUsers([
        {'localId': 'u1', 'customAttributes': '{"ws":"ws-1","role":"authority"}'}
      ]);
      await expectLater(a.setWebsiteRole('u1', WebsiteRole.publisher), throwsA(isA<StateError>()));
      expect(log.where((r) => r.url.path.endsWith(':update')), isEmpty);
    });
  });
}
// Authored by: Moazzam Samoo
