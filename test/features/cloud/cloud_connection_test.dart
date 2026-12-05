import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:showroom_firestore/showroom_firestore.dart';
import 'package:tahir_showroom/app/features/cloud/data/cloud_connection.dart';

void main() {
  test('the sync store calls this app\'s Firestore as the signed-in owner', () async {
    final seen = <http.BaseRequest>[];
    final store = CloudConnection.storeWith(
      ({bool refresh = false}) async => 'owner-token',
      client: MockClient((r) async {
        seen.add(r);
        return http.Response('{"fields": {"changeSeq": {"integerValue": "7"}}}', 200);
      }),
    );
    expect(await store.changeSeq('ws-abc123'), 7);
    final r = seen.single;
    expect(r.headers['authorization'], 'Bearer owner-token');
    expect(r.url.path,
        '/v1/projects/showroom-management-syst-6a941/databases/(default)/documents/workspaces/ws-abc123');
  });
  // The Firestore plugin on Windows keeps the token from before the
  // approval (no `ws` claim: 403, found live); workspace documents are read
  // over REST with a fresh token, like the sync.
  test('the subscription is read over REST as the owner, timestamps as DateTime', () async {
    final seen = <http.BaseRequest>[];
    final read = CloudConnection.subscriptionReaderWith(
      ({bool refresh = false}) async => 'owner-token',
      client: MockClient((r) async {
        seen.add(r);
        return http.Response(
            '{"fields": {"trialEndsAt": {"stringValue": "2026-12-21"}, "paymentPending": {"booleanValue": false},'
            ' "syncUntil": {"timestampValue": "2026-12-21T00:00:00Z"}}}',
            200);
      }),
    );
    final d = (await read('ws-abc123'))!;
    expect(d['trialEndsAt'], '2026-12-21');
    expect(d['paymentPending'], isFalse);
    expect(d['syncUntil'], DateTime.utc(2026, 12, 21));
    expect(seen.single.headers['authorization'], 'Bearer owner-token');
    expect(seen.single.url.path, endsWith('/documents/subscriptions/ws-abc123'));
  });

  test('no subscription is null; refused is an error', () async {
    Future<Map<String, Object?>?> Function(String) reader(int code) => CloudConnection.subscriptionReaderWith(
        ({bool refresh = false}) async => 't',
        client: MockClient((_) async => http.Response('{"error": {"code": $code}}', code)));
    expect(await reader(404)('ws-1'), isNull);
    await expectLater(reader(403)('ws-1'), throwsA(isA<FirestoreException>()));
  });
}
// Authored by: Moazzam Samoo
