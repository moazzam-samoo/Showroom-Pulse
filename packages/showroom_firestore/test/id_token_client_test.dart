import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:showroom_firestore/showroom_firestore.dart';
import 'package:test/test.dart';

/// The Windows app and the phone call Firestore as the signed-in owner: every
/// request carries the Firebase ID token, so the security rules apply.
void main() {
  test('every request carries the current ID token', () async {
    final seen = <String?>[];
    final c = IdTokenClient(
      MockClient((r) async {
        seen.add(r.headers['authorization']);
        return http.Response('{}', 200);
      }),
      token: ({bool refresh = false}) async => 'tok-1',
    );
    await c.get(Uri.parse('https://firestore.googleapis.com/v1/x'));
    await c.post(Uri.parse('https://firestore.googleapis.com/v1/y'), body: '{}');
    expect(seen, ['Bearer tok-1', 'Bearer tok-1']);
  });

  test('an expired token (401) is refreshed once and the request sent again with its body', () async {
    final seen = <(String?, String)>[];
    var refreshed = 0;
    final c = IdTokenClient(
      MockClient((r) async {
        seen.add((r.headers['authorization'], r.body));
        return http.Response('{}', r.headers['authorization'] == 'Bearer new' ? 200 : 401);
      }),
      token: ({bool refresh = false}) async {
        if (refresh) refreshed++;
        return refresh ? 'new' : 'old';
      },
    );
    final r = await c.post(Uri.parse('https://x/v1/y'), body: '{"a":1}');
    expect(r.statusCode, 200);
    expect(refreshed, 1);
    expect(seen, [('Bearer old', '{"a":1}'), ('Bearer new', '{"a":1}')]);
  });

  test('a second 401 is returned as it is (no endless loop)', () async {
    var calls = 0;
    final c = IdTokenClient(
      MockClient((r) async {
        calls++;
        return http.Response('{}', 401);
      }),
      token: ({bool refresh = false}) async => 't',
    );
    expect((await c.get(Uri.parse('https://x/v1/y'))).statusCode, 401);
    expect(calls, 2);
  });

  test('refused (403) with a token from before the approval: a fresh token (new claims) is tried once', () async {
    // After a restart Firebase on Windows hands back the token it saved,
    // made before the License Manager gave the login its workspace.
    final seen = <(String?, String)>[];
    var refreshed = 0;
    final c = IdTokenClient(
      MockClient((r) async {
        seen.add((r.headers['authorization'], r.body));
        return http.Response('{}', r.headers['authorization'] == 'Bearer with-ws' ? 200 : 403);
      }),
      token: ({bool refresh = false}) async {
        if (refresh) refreshed++;
        return refresh ? 'with-ws' : 'no-ws';
      },
    );
    expect((await c.get(Uri.parse('https://x/v1/sub'))).statusCode, 200);
    expect((await c.post(Uri.parse('https://x/v1/y'), body: '{"a":1}')).statusCode, 200);
    expect(refreshed, 2);
    expect(seen.last, ('Bearer with-ws', '{"a":1}'));
  });

  test('still refused with a fresh token: the 403 is returned (no endless loop)', () async {
    var calls = 0;
    final c = IdTokenClient(
      MockClient((r) async {
        calls++;
        return http.Response('{}', 403);
      }),
      token: ({bool refresh = false}) async => 't',
    );
    expect((await c.get(Uri.parse('https://x/v1/y'))).statusCode, 403);
    expect(calls, 2);
  });

  test('without a signed-in user nothing is sent', () async {
    var calls = 0;
    final c = IdTokenClient(
      MockClient((r) async {
        calls++;
        return http.Response('{}', 200);
      }),
      token: ({bool refresh = false}) async => null,
    );
    await expectLater(c.get(Uri.parse('https://x/v1/y')), throwsA(isA<NotSignedInException>()));
    expect(calls, 0);
  });
}
// Authored by: Moazzam Samoo
