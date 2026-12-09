import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:showroom_firestore/showroom_firestore.dart';
import 'package:showroom_sync/showroom_sync.dart';
import 'package:test/test.dart';

/// One document read or written over REST (the phone's member doc,
/// workspace heartbeat, subscription).
void main() {
  const root = 'projects/p/databases/(default)/documents';

  FirestoreDocs docsWith(Future<http.Response> Function(http.Request) handler,
          {List<http.Request>? log, void Function(DateTime)? onServerDate}) =>
      FirestoreDocs(
        MockClient((r) {
          log?.add(r);
          return handler(r);
        }),
        projectId: 'p',
        onServerDate: onServerDate,
      );

  test('get returns data and updateTime', () async {
    final log = <http.Request>[];
    DateTime? serverDate;
    final docs = docsWith(
      (_) async => http.Response(
        jsonEncode({
          'name': '$root/workspaces/ws-1',
          'fields': FirestoreCodec.encodeFields({'changeSeq': 12, 'pcCloudOn': true}),
          'updateTime': '2026-12-07T10:00:00.123456Z',
        }),
        200,
        headers: {'date': 'Mon, 07 Dec 2026 10:00:05 GMT'},
      ),
      log: log,
      onServerDate: (d) => serverDate = d,
    );

    final doc = await docs.get('workspaces/ws-1');

    expect(log.single.method, 'GET');
    expect(log.single.url.toString(), 'https://firestore.googleapis.com/v1/$root/workspaces/ws-1');
    expect(doc!.data, {'changeSeq': 12, 'pcCloudOn': true});
    expect(doc.updateTime, '2026-12-07T10:00:00.123456Z');
    expect(serverDate, DateTime.utc(2026, 12, 7, 10, 0, 5));
  });

  test('update sends updateMask, exists precondition and server-time transforms in one commit',
      () async {
    final log = <http.Request>[];
    final docs = docsWith((_) async => http.Response('{"writeResults":[{}]}', 200), log: log);

    await docs.update('workspaces/ws-1/members/u1', {'status': 'revoked', 'revokedBy': 'phone'},
        serverTime: ['revokedAt']);

    final req = log.single;
    expect(req.method, 'POST');
    expect(req.url.toString(), 'https://firestore.googleapis.com/v1/$root:commit');
    final writes = (jsonDecode(req.body) as Map<String, dynamic>)['writes'] as List;
    final w = writes.single as Map<String, dynamic>;
    final update = w['update'] as Map<String, dynamic>;
    expect(update['name'], '$root/workspaces/ws-1/members/u1');
    expect(FirestoreCodec.decodeFields(update['fields'] as Map<String, dynamic>),
        {'status': 'revoked', 'revokedBy': 'phone'});
    expect(w['updateMask'], {
      'fieldPaths': ['status', 'revokedBy']
    });
    expect(w['currentDocument'], {'exists': true});
    expect(w['updateTransforms'], [
      {'fieldPath': 'revokedAt', 'setToServerValue': 'REQUEST_TIME'}
    ]);
  });

  test('update without mustExist sends no precondition', () async {
    final log = <http.Request>[];
    final docs = docsWith((_) async => http.Response('{"writeResults":[{}]}', 200), log: log);
    await docs.update('pairings/123456', {'phoneName': 'SM-A175F'}, mustExist: false);
    final w = ((jsonDecode(log.single.body) as Map)['writes'] as List).single as Map;
    expect(w.containsKey('currentDocument'), isFalse);
    expect(w.containsKey('updateTransforms'), isFalse);
  });

  test('404 returns null', () async {
    final docs = docsWith((_) async => http.Response(
        '{"error":{"code":404,"status":"NOT_FOUND","message":"no"}}', 404));
    expect(await docs.get('workspaces/ws-1/members/u1'), isNull);
  });

  test('403 throws PermissionDenied', () async {
    final docs = docsWith((_) async => http.Response(
        '{"error":{"code":403,"status":"PERMISSION_DENIED","message":"no"}}', 403));
    expect(() => docs.get('subscriptions/ws-1'), throwsA(isA<PermissionDeniedException>()));
    expect(() => docs.update('workspaces/ws-1/members/u1', {'status': 'revoked'}),
        throwsA(isA<PermissionDeniedException>()));
  });

  test('an unreachable or overloaded server is a network error', () async {
    final docs = docsWith((_) async => http.Response('busy', 503));
    expect(() => docs.get('workspaces/ws-1'), throwsA(isA<SyncNetworkException>()));
    final cut = docsWith((_) async => throw http.ClientException('reset'));
    expect(() => cut.get('workspaces/ws-1'), throwsA(isA<SyncNetworkException>()));
  });

  test('an overloaded server carries its HTTP status; a lost connection has none', () async {
    final busy = docsWith((_) async => http.Response('busy', 503));
    await expectLater(busy.get('workspaces/ws-1'),
        throwsA(isA<SyncNetworkException>().having((e) => e.status, 'status', 503)));
    final cut = docsWith((_) async => throw http.ClientException('reset'));
    await expectLater(cut.get('workspaces/ws-1'),
        throwsA(isA<SyncNetworkException>().having((e) => e.status, 'status', isNull)));
  });
}
// Authored by: Moazzam Samoo
