import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:showroom_sync/showroom_sync.dart';
import 'package:showroom_firestore/showroom_firestore.dart';
import 'package:test/test.dart';

/// FirestoreSyncStore without the network: requests it builds and how it
/// reads Firestore's answers.
void main() {
  SyncCommand cmd(String uid) => SyncCommand(
        uid: uid,
        type: 'RecordPayment',
        schemaVersion: 1,
        branchId: 'SDR',
        deviceId: 'PC-A',
        payload: {'contract': 'C1', 'amountPaisa': 500000},
        clientTime: DateTime.utc(2026, 12, 4, 10),
      );

  FirestoreSyncStore storeWith(Future<http.Response> Function(http.Request) handler,
          {List<http.Request>? log}) =>
      FirestoreSyncStore(
        MockClient((r) {
          log?.add(r);
          return handler(r);
        }),
        projectId: 'p',
        root: 'sync_spike/run-1',
      );

  test('host points the store at the emulator', () async {
    final log = <http.Request>[];
    final s = FirestoreSyncStore(MockClient((r) async {
      log.add(r);
      return http.Response('{"error":{"code":404}}', 404);
    }), projectId: 'demo-showroom', host: 'http://127.0.0.1:8085');
    expect(await s.changeSeq('ws-1'), 0);
    expect(log.single.url.toString(),
        'http://127.0.0.1:8085/v1/projects/demo-showroom/databases/(default)/documents/workspaces/ws-1');
  });

  test('paths live under the scratch root', () {
    final s = storeWith((_) async => http.Response('{}', 200));
    expect(s.docName('ws-1', 'commands/c1'),
        'projects/p/databases/(default)/documents/sync_spike/run-1/workspaces/ws-1/commands/c1');
    final live = FirestoreSyncStore(MockClient((_) async => http.Response('{}', 200)), projectId: 'p');
    expect(live.docName('ws-1', ''), 'projects/p/databases/(default)/documents/workspaces/ws-1');
  });

  test('a new command is created with an exists=false precondition', () async {
    final log = <http.Request>[];
    final s = storeWith((_) async => http.Response('{"writeResults":[{}]}', 200), log: log);
    expect(await s.createCommand('ws-1', cmd('c1')), isTrue);
    final body = jsonDecode(log.single.body) as Map<String, dynamic>;
    final write = (body['writes'] as List).single as Map<String, dynamic>;
    expect(write['currentDocument'], {'exists': false});
    final fields = FirestoreCodec.decodeFields(
        (write['update'] as Map<String, dynamic>)['fields'] as Map<String, dynamic>);
    expect(fields['status'], 'pending');
    expect(fields['payload'], {'contract': 'C1', 'amountPaisa': 500000});
  });

  test('a command that already exists reports false (a retry)', () async {
    final s = storeWith((_) async => http.Response(
        '{"error":{"code":409,"status":"ALREADY_EXISTS","message":"exists"}}', 409));
    expect(await s.createCommand('ws-1', cmd('c1')), isFalse);
  });

  test('unreachable, overloaded or rate-limited Firestore is a network error', () async {
    for (final status in [429, 500, 503, 504]) {
      final s = storeWith((_) async => http.Response('{"error":{}}', status));
      await expectLater(s.createCommand('ws-1', cmd('c1')), throwsA(isA<SyncNetworkException>()),
          reason: '$status');
    }
    final cut = FirestoreSyncStore(
        MockClient((_) async => throw http.ClientException('connection reset')),
        projectId: 'p');
    await expectLater(cut.command('ws-1', 'c1'), throwsA(isA<SyncNetworkException>()));
  });

  test('a bad request is a real error, not retried as a network problem', () async {
    final s = storeWith((_) async => http.Response('{"error":{"status":"INVALID_ARGUMENT"}}', 400));
    await expectLater(s.createCommand('ws-1', cmd('c1')), throwsA(isA<FirestoreException>()));
  });

  test('a command document is read back with its status', () async {
    final s = storeWith((_) async => http.Response(
        jsonEncode({
          'name': 'x/commands/c1',
          'fields': FirestoreCodec.encodeFields({
            'type': 'RecordPayment',
            'schemaVersion': 1,
            'branchId': 'SDR',
            'deviceId': 'PC-A',
            'payload': {'contract': 'C1', 'amountPaisa': 1},
            'clientTime': DateTime.utc(2026, 12, 4),
            'status': 'applied',
            'appliedSeq': 7,
          }),
        }),
        200));
    final c = (await s.command('ws-1', 'c1'))!;
    expect((c.uid, c.status, c.appliedSeq), ('c1', CommandStatus.applied, 7));
  });

  // An owner's login (Firebase rules) may not open a read-write transaction
  // over REST (403, found by the live Go Online simulation), so publish and
  // apply read the workspace, then commit with an updateTime precondition.
  group('without read-write transactions', () {
    const wsDoc = '{"name":"projects/p/databases/(default)/documents/sync_spike/run-1/workspaces/ws-1",'
        '"fields":{"changeSeq":{"integerValue":"7"}},"updateTime":"2026-12-06T10:00:00.123456Z"}';
    SyncRecord rec(String uid) =>
        SyncRecord(type: 'bike', uid: uid, branchId: 'SDR', data: const {'maker': 'Honda'});

    test('publish reads the workspace and commits with its updateTime as precondition', () async {
      final log = <http.Request>[];
      final s = storeWith((r) async {
        if (r.method == 'GET') return http.Response(wsDoc, 200);
        return http.Response('{"writeResults":[{},{}]}', 200);
      }, log: log);
      expect(await s.publish('ws-1', [rec('b1')], afterSeq: 7), 8);
      expect(log.map((r) => r.url.path), isNot(contains(endsWith(':beginTransaction'))));
      final commit = jsonDecode(log.last.body) as Map<String, dynamic>;
      expect(commit.containsKey('transaction'), isFalse);
      final ws = (commit['writes'] as List).last as Map<String, dynamic>;
      expect(ws['currentDocument'], {'updateTime': '2026-12-06T10:00:00.123456Z'});
    });

    test('the first publish to a new workspace needs it not to exist yet', () async {
      final log = <http.Request>[];
      final s = storeWith((r) async {
        if (r.method == 'GET') return http.Response('{"error":{"code":404,"status":"NOT_FOUND"}}', 404);
        return http.Response('{"writeResults":[{},{}]}', 200);
      }, log: log);
      expect(await s.publish('ws-1', [rec('b1')], afterSeq: 0), 1);
      final ws = ((jsonDecode(log.last.body) as Map)['writes'] as List).last as Map;
      expect(ws['currentDocument'], {'exists': false});
    });

    test('a workspace that moved before the commit is a seq conflict', () async {
      var gets = 0;
      final s = storeWith((r) async {
        if (r.method == 'GET') {
          gets++;
          return http.Response(gets == 1 ? wsDoc : wsDoc.replaceFirst('"7"', '9'), 200);
        }
        return http.Response('{"error":{"code":400,"status":"FAILED_PRECONDITION","message":"stale"}}', 400);
      });
      await expectLater(s.publish('ws-1', [rec('b1')], afterSeq: 7),
          throwsA(isA<SeqConflictException>().having((e) => e.actual, 'actual', 9)));
    });

    test('applying a command commits with preconditions on the workspace and the command', () async {
      final log = <http.Request>[];
      const cmdDoc = '{"name":"projects/p/databases/(default)/documents/sync_spike/run-1/workspaces/ws-1/commands/c1",'
          '"fields":{"type":{"stringValue":"RecordPayment"},"schemaVersion":{"integerValue":"1"},'
          '"branchId":{"stringValue":"SDR"},"deviceId":{"stringValue":"PC-A"},"payload":{"mapValue":{}},"clientTime":{"timestampValue":"2026-12-06T10:00:00Z"},'
          '"status":{"stringValue":"pending"}},"updateTime":"2026-12-06T10:00:01Z"}';
      final s = storeWith((r) async {
        if (r.method == 'GET') return http.Response(r.url.path.endsWith('/c1') ? cmdDoc : wsDoc, 200);
        return http.Response('{"writeResults":[{},{},{}]}', 200);
      }, log: log);
      expect(await s.applyCommand('ws-1', 'c1', [rec('b1')]), 8);
      expect(log.map((r) => r.url.path), isNot(contains(endsWith(':beginTransaction'))));
      final commit = jsonDecode(log.last.body) as Map<String, dynamic>;
      expect(commit.containsKey('transaction'), isFalse);
      final writes = (commit['writes'] as List).cast<Map<String, dynamic>>();
      expect(writes[1]['currentDocument'], {'updateTime': '2026-12-06T10:00:01Z'});
      expect(writes[2]['currentDocument'], {'updateTime': '2026-12-06T10:00:00.123456Z'});
    });
  });

  group('heartbeat and status (the phone reads them)', () {
    const ws = 'projects/p/databases/(default)/documents/sync_spike/run-1/workspaces/ws-1';
    Future<Map<String, dynamic>> oneWrite(Future<void> Function(FirestoreSyncStore s) call) async {
      final log = <http.Request>[];
      await call(storeWith((r) async => http.Response('{"writeResults":[{}]}', 200), log: log));
      expect(log.single.url.path, endsWith(':commit'));
      return ((jsonDecode(log.single.body) as Map)['writes'] as List).single as Map<String, dynamic>;
    }

    test('heartbeat: pcCloudOn true and publishedSeq, pcSeenAt as server time, only on an existing workspace',
        () async {
      final w = await oneWrite((s) => s.writeHeartbeat('ws-1', publishedSeq: 12));
      expect(w['update']['name'], ws);
      expect(w['update']['fields'], {
        'pcCloudOn': {'booleanValue': true},
        'publishedSeq': {'integerValue': '12'},
      });
      expect(w['updateMask'], {
        'fieldPaths': ['pcCloudOn', 'publishedSeq'],
      });
      expect(w['updateTransforms'], [
        {'fieldPath': 'pcSeenAt', 'setToServerValue': 'REQUEST_TIME'},
      ]);
      expect(w['currentDocument'], {'exists': true});
    });

    test('heartbeat without publishedSeq leaves it alone', () async {
      final w = await oneWrite((s) => s.writeHeartbeat('ws-1', publishedSeq: null));
      expect(w['updateMask'], {
        'fieldPaths': ['pcCloudOn'],
      });
    });

    test('status: Cloud off, no data fields', () async {
      final w = await oneWrite((s) => s.writeStatus('ws-1', cloudOn: false));
      expect(w['update']['fields'], {
        'pcCloudOn': {'booleanValue': false},
      });
      expect(w['updateMask'], {
        'fieldPaths': ['pcCloudOn'],
      });
      expect(w.containsKey('updateTransforms'), isFalse);
    });

    test('status: the payment state with proofAt as server time, never the TID or amount', () async {
      final w = await oneWrite((s) => s.writeStatus('ws-1', proofState: 'waiting'));
      expect(w['update']['fields'], {
        'proofState': {'stringValue': 'waiting'},
      });
      expect(w['updateTransforms'], [
        {'fieldPath': 'proofAt', 'setToServerValue': 'REQUEST_TIME'},
      ]);
      expect(() => storeWith((_) async => http.Response('{}', 200)).writeStatus('ws-1', proofState: 'paid'),
          throwsArgumentError);
    });

    test('a refused write is an error; no connection is a network error', () async {
      await expectLater(
          storeWith((_) async => http.Response('{"error":{"code":403,"status":"PERMISSION_DENIED"}}', 403))
              .writeHeartbeat('ws-1', publishedSeq: 1),
          throwsA(isA<FirestoreException>()));
      await expectLater(
          FirestoreSyncStore(MockClient((_) async => throw http.ClientException('reset')), projectId: 'p')
              .writeStatus('ws-1', cloudOn: false),
          throwsA(isA<SyncNetworkException>()));
    });
  });
}
// Authored by: Moazzam Samoo
