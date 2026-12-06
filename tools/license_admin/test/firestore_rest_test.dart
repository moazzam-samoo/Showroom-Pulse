import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:license_admin/firestore_rest.dart';
import 'package:test/test.dart';

void main() {
  group('value codec', () {
    test('round-trips every supported type', () {
      final data = <String, Object?>{
        's': 'text',
        'i': 42,
        'd': 1.5,
        'b': true,
        'n': null,
        't': DateTime.utc(2026, 12, 4, 10, 30),
        'l': ['a', 1],
        'm': {'x': 'y', 'k': 2},
      };
      final fields = FirestoreCodec.encodeFields(data);
      expect(fields['i'], {'integerValue': '42'});
      expect(fields['t'], {'timestampValue': '2026-12-04T10:30:00.000Z'});
      expect(FirestoreCodec.decodeFields(
              jsonDecode(jsonEncode(fields)) as Map<String, dynamic>),
          data);
    });

    test('an empty array decodes to an empty list', () {
      expect(
          FirestoreCodec.decodeFields({
            'l': {'arrayValue': <String, dynamic>{}}
          }),
          {'l': <Object?>[]});
    });
  });

  group('FirestoreRest', () {
    const base =
        '/v1/projects/p1/databases/(default)/documents';
    late List<http.Request> requests;
    late Map<String, http.Response Function(http.Request)> routes;

    FirestoreRest store() => FirestoreRest(
          MockClient((r) async {
            requests.add(r);
            final key = '${r.method} ${r.url.path}';
            final handler = routes[key];
            return handler == null ? http.Response('{}', 404) : handler(r);
          }),
          projectId: 'p1',
        );

    setUp(() {
      requests = [];
      routes = {};
    });

    test('get returns null for a missing document', () async {
      expect(await store().get('showrooms/x'), isNull);
    });

    test('get decodes fields', () async {
      routes['GET $base/showrooms/x'] = (_) => http.Response(
          jsonEncode({
            'name': 'projects/p1/databases/(default)/documents/showrooms/x',
            'fields': {
              'name': {'stringValue': 'Demo'}
            }
          }),
          200);
      expect(await store().get('showrooms/x'), {'name': 'Demo'});
    });

    test('list follows nextPageToken and returns ids', () async {
      routes['GET $base/showrooms'] = (r) {
        final page = r.url.queryParameters['pageToken'];
        return http.Response(
            jsonEncode({
              'documents': [
                {
                  'name': '.../showrooms/${page == null ? 'a' : 'b'}',
                  'fields': {
                    'n': {'integerValue': page == null ? '1' : '2'}
                  }
                }
              ],
              if (page == null) 'nextPageToken': 'T2',
            }),
            200);
      };
      final docs = await store().list('showrooms');
      expect(docs.map((d) => (d.id, d.data['n'])), [('a', 1), ('b', 2)]);
    });

    test('list of an empty or missing collection is empty', () async {
      routes['GET $base/empty'] = (_) => http.Response('{}', 200);
      expect(await store().list('empty'), isEmpty);
      expect(await store().list('missing'), isEmpty);
    });

    test('set replaces the document with PATCH', () async {
      routes['PATCH $base/licenses/PC-1'] = (_) => http.Response('{}', 200);
      await store().set('licenses/PC-1', {'token': 'T'});
      expect(requests.single.method, 'PATCH');
      expect(jsonDecode(requests.single.body)['fields']['token'],
          {'stringValue': 'T'});
    });

    test('add posts to the collection and returns the new id', () async {
      routes['POST $base/showrooms/a/history'] = (_) => http.Response(
          jsonEncode({'name': '.../showrooms/a/history/NEWID'}), 200);
      expect(await store().add('showrooms/a/history', {'x': 1}), 'NEWID');
    });

    test('delete ignores a missing document', () async {
      routes['DELETE $base/licenses/PC-1'] = (_) => http.Response('{}', 200);
      await store().delete('licenses/PC-1');
      await store().delete('licenses/none');
    });

    test('a server error is reported with the status and body', () async {
      routes['PATCH $base/licenses/PC-1'] =
          (_) => http.Response('PERMISSION_DENIED', 403);
      expect(store().set('licenses/PC-1', {}),
          throwsA(isA<FirestoreException>()
              .having((e) => e.toString(), 'text', contains('403'))));
    });
  });

  group('MemoryDocStore', () {
    test('behaves like a document store', () async {
      final s = MemoryDocStore();
      await s.set('a/1', {'x': 1});
      final id = await s.add('a', {'x': 2});
      await s.set('a/1/sub/z', {'y': 1});
      expect((await s.list('a')).map((d) => d.id), containsAll(['1', id]));
      expect((await s.list('a')).length, 2, reason: 'sub-collections are not listed');
      expect(await s.list('a/1/sub'), hasLength(1));
      await s.delete('a/1');
      expect(await s.get('a/1'), isNull);
    });
  });

  group('versions and all-or-nothing writes (MemoryDocStore)', () {
    test('read gives a version that moves on with each write', () async {
      final m = MemoryDocStore();
      expect(await m.read('a/1'), isNull);
      await m.set('a/1', {'x': 1});
      final v1 = (await m.read('a/1'))!;
      await m.set('a/1', {'x': 2});
      final v2 = (await m.read('a/1'))!;
      expect((v1.data['x'], v2.data['x']), (1, 2));
      expect(v1.version, isNot(v2.version));
    });

    test('a commit whose document changed meanwhile writes nothing', () async {
      final m = MemoryDocStore();
      await m.set('a/1', {'x': 1});
      final seen = (await m.read('a/1'))!;
      await m.set('a/1', {'x': 2});
      final ok = await m.commit([
        DocWrite.set('a/2', {'y': 1}),
        DocWrite.set('a/1', {'x': 3}, ifVersion: seen.version),
      ]);
      expect(ok, isFalse);
      expect(m.docs['a/1'], {'x': 2});
      expect(m.docs['a/2'], isNull);
    });

    test('mustNotExist refuses a document that is there; delete with a version', () async {
      final m = MemoryDocStore();
      await m.set('a/1', {'x': 1});
      expect(await m.commit([DocWrite.set('a/1', {'x': 9}, mustNotExist: true)]), isFalse);
      expect(await m.commit([DocWrite.set('a/3', {'x': 9}, mustNotExist: true)]), isTrue);
      final v = (await m.read('a/1'))!.version;
      expect(await m.commit([DocWrite.delete('a/1', ifVersion: v)]), isTrue);
      expect(m.docs.containsKey('a/1'), isFalse);
    });
  });

  group('versions and all-or-nothing writes (FirestoreRest)', () {
    const root = 'projects/p1/databases/(default)';
    test('read keeps updateTime as the version', () async {
      final s = FirestoreRest(
          MockClient((r) async => http.Response(
              jsonEncode({
                'name': '$root/documents/a/1',
                'updateTime': '2026-12-06T10:00:00.123456Z',
                'fields': {'x': {'integerValue': '1'}},
              }),
              200)),
          projectId: 'p1');
      final d = (await s.read('a/1'))!;
      expect(d.data, {'x': 1});
      expect(d.version, '2026-12-06T10:00:00.123456Z');
    });

    test('commit sends one request with the preconditions; a failed one is false', () async {
      late Map<String, dynamic> sent;
      var status = 200;
      var body = '{}';
      final s = FirestoreRest(
          MockClient((r) async {
            expect((r.method, r.url.path), ('POST', '/v1/$root/documents:commit'));
            sent = jsonDecode(r.body) as Map<String, dynamic>;
            return http.Response(body, status);
          }),
          projectId: 'p1');
      expect(
          await s.commit([
            DocWrite.set('a/1', {'x': 1}, ifVersion: 'v1'),
            DocWrite.set('a/2', {'y': 2}, mustNotExist: true),
            DocWrite.delete('a/3'),
          ]),
          isTrue);
      final w = sent['writes'] as List;
      expect(w[0]['update']['name'], '$root/documents/a/1');
      expect(w[0]['currentDocument'], {'updateTime': 'v1'});
      expect(w[1]['currentDocument'], {'exists': false});
      expect(w[2], {'delete': '$root/documents/a/3'});

      for (final (code, text) in [
        (400, '{"error":{"status":"FAILED_PRECONDITION"}}'),
        (409, '{"error":{"status":"ALREADY_EXISTS"}}'),
        (404, '{"error":{"status":"NOT_FOUND"}}'),
      ]) {
        (status, body) = (code, text);
        expect(await s.commit([DocWrite.set('a/1', {'x': 1}, ifVersion: 'v1')]), isFalse);
      }
      (status, body) = (403, '{"error":{"status":"PERMISSION_DENIED"}}');
      await expectLater(s.commit([DocWrite.delete('a/1')]), throwsA(isA<FirestoreException>()));
    });
    test('update changes only the named fields of a document that exists (a mask, not a rewrite)', () async {
      late http.Request sent;
      final s = FirestoreRest(
          MockClient((r) async {
            sent = r;
            return http.Response('{}', 200);
          }),
          projectId: 'p1');
      await s.update('trial_requests/u1', {'status': 'approved', 'workspace': 'ws-1'});
      expect((sent.method, sent.url.path), ('PATCH', '/v1/$root/documents/trial_requests/u1'));
      expect(sent.url.queryParametersAll['updateMask.fieldPaths'], ['status', 'workspace']);
      expect(sent.url.queryParameters['currentDocument.exists'], 'true');
      expect((jsonDecode(sent.body) as Map)['fields'], {
        'status': {'stringValue': 'approved'},
        'workspace': {'stringValue': 'ws-1'},
      });
    });

    test('MemoryDocStore.update keeps the other fields; a missing document is an error', () async {
      final m = MemoryDocStore()..docs['a/1'] = {'image': 'big', 'status': 'pending'};
      await m.update('a/1', {'status': 'approved'});
      expect(m.docs['a/1'], {'image': 'big', 'status': 'approved'});
      await expectLater(m.update('a/2', {'x': 1}), throwsA(isA<StateError>()));
    });
  });
}
// Authored by: Moazzam Samoo
