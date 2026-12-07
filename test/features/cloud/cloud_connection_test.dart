import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:showroom_firestore/showroom_firestore.dart';
import 'package:tahir_showroom/app/features/cloud/data/cloud_connection.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_account.dart';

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
    expect(
        r.url.path, '/v1/projects/showroom-management-syst-6a941/databases/(default)/documents/workspaces/ws-abc123');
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
    Future<Map<String, Object?>?> Function(String) reader(int code) =>
        CloudConnection.subscriptionReaderWith(({bool refresh = false}) async => 't',
            client: MockClient((_) async => http.Response('{"error": {"code": $code}}', code)));
    expect(await reader(404)('ws-1'), isNull);
    await expectLater(reader(403)('ws-1'), throwsA(isA<FirestoreException>()));
  });

  test('refused because the online copy was deleted: told by the own request (closed), as a deleted subscription',
      () async {
    final read = CloudConnection.subscriptionReaderWith(({bool refresh = false}) async => 't',
        client: MockClient((_) async => http.Response('{"error": {"code": 403}}', 403)),
        ownRequest: () async => {'status': 'closed', 'workspace': 'ws-1', 'deletedOn': '2026-12-05'});
    final d = (await read('ws-1'))!;
    expect(d['deletedAt'], '2026-12-05');
    // another workspace closed, or no request: still an error
    await expectLater(read('ws-2'), throwsA(isA<FirestoreException>()));
  });

  // Found in the manual test 2026-12-06: after the link click the Firestore
  // plugin on Windows read trial_requests/<uid> without the new login
  // (permission denied), so the wizard stayed on "Verify your email".
  group('trial request over REST as the owner', () {
    test('read: the document, or null when there is none', () async {
      final seen = <http.BaseRequest>[];
      final store = CloudConnection.trialRequestsWith(({bool refresh = false}) async => 'owner-token',
          client: MockClient((r) async {
        seen.add(r);
        return r.url.path.endsWith('/u1')
            ? http.Response(
                '{"fields": {"status": {"stringValue": "approved"}, "workspace": {"stringValue": "ws-1"}}}', 200)
            : http.Response('{}', 404);
      }));
      expect(await store.read('u1'), {'status': 'approved', 'workspace': 'ws-1'});
      expect(await store.read('u2'), isNull);
      expect(seen.first.headers['authorization'], 'Bearer owner-token');
      expect(seen.first.url.path, endsWith('/documents/trial_requests/u1'));
    });

    test('write: one commit with the server time as createdAt', () async {
      late Map<String, dynamic> body;
      final store =
          CloudConnection.trialRequestsWith(({bool refresh = false}) async => 't', client: MockClient((r) async {
        expect(r.url.path, endsWith('/documents:commit'));
        body = jsonDecode(r.body) as Map<String, dynamic>;
        return http.Response('{}', 200);
      }));
      await store.write('u1', {'showroom': 'Ali Motors', 'status': 'pending'});
      final w = (body['writes'] as List).single as Map;
      expect(w['update']['name'], endsWith('/documents/trial_requests/u1'));
      expect(w['update']['fields']['showroom'], {'stringValue': 'Ali Motors'});
      expect(w['updateTransforms'], [
        {'fieldPath': 'createdAt', 'setToServerValue': 'REQUEST_TIME'}
      ]);
    });

    test('failures become the wizard\'s errors: refused, and offline', () async {
      final refused = CloudConnection.trialRequestsWith(({bool refresh = false}) async => 't',
          client: MockClient((_) async => http.Response('{"error": {"code": 403}}', 403)));
      await expectLater(
          refused.read('u1'), throwsA(isA<CloudAuthError>().having((e) => e.kind, 'kind', CloudAuthErrorKind.refused)));
      final offline = CloudConnection.trialRequestsWith(({bool refresh = false}) async => 't',
          client: MockClient((_) async => throw http.ClientException('no network')));
      await expectLater(
          offline.read('u1'), throwsA(isA<CloudAuthError>().having((e) => e.kind, 'kind', CloudAuthErrorKind.network)));
    });
  });

  test('Revoke a phone sets its member doc to revoked and never deletes it (plan Task 1b)', () async {
    final log = <http.Request>[];
    final pairings = CloudConnection.pairingsWith(({bool refresh = false}) async => 't',
        client: MockClient((r) async {
      log.add(r);
      return http.Response('{"writeResults":[{}]}', 200);
    }));
    await pairings.revoke('ws-1', 'phone-1');
    expect(log.map((r) => r.method), ['POST']);
    expect(log.single.url.path, endsWith(':commit'));
    final w = ((jsonDecode(log.single.body) as Map)['writes'] as List).single as Map;
    expect(w.containsKey('delete'), isFalse);
    expect((w['update'] as Map)['name'], endsWith('/workspaces/ws-1/members/phone-1'));
    expect((w['update'] as Map)['fields'], {
      'status': {'stringValue': 'revoked'},
    });
    expect(w['updateMask'], {
      'fieldPaths': ['status'],
    });
  });
}
// Authored by: Moazzam Samoo
