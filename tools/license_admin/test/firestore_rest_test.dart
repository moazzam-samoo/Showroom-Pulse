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
}
// Authored by: Moazzam Samoo
