import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:license_admin/license_admin.dart';
import 'package:showroom_sync/showroom_sync.dart';
import 'package:sync_spike/firestore_sync_store.dart';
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
}
// Authored by: Moazzam Samoo
