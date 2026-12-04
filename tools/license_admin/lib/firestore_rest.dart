import 'dart:convert';

import 'package:http/http.dart' as http;

/// A Firestore document: its id (last path segment) and decoded fields.
class StoredDoc {
  const StoredDoc(this.id, this.data);
  final String id;
  final Map<String, Object?> data;
}

/// The few Firestore operations the license tools need. Paths are relative
/// to the database root, e.g. `showrooms/abc` or `showrooms/abc/history`.
abstract interface class DocStore {
  Future<Map<String, Object?>?> get(String path);
  Future<List<StoredDoc>> list(String collectionPath);

  /// Creates or fully replaces the document.
  Future<void> set(String path, Map<String, Object?> data);

  /// Creates a document with a generated id and returns the id.
  Future<String> add(String collectionPath, Map<String, Object?> data);

  /// Deletes the document; a missing document is not an error.
  Future<void> delete(String path);
}

class FirestoreException implements Exception {
  const FirestoreException(this.status, this.body, this.what);
  final int status;
  final String body;
  final String what;
  @override
  String toString() => 'Firestore refused $what ($status): $body';
}

/// Converts between Dart values and Firestore REST `Value` JSON.
class FirestoreCodec {
  FirestoreCodec._();

  static Map<String, Object?> encodeFields(Map<String, Object?> data) =>
      {for (final e in data.entries) e.key: encode(e.value)};

  static Map<String, Object?> encode(Object? v) => switch (v) {
        null => {'nullValue': null},
        bool b => {'booleanValue': b},
        int i => {'integerValue': '$i'},
        double d => {'doubleValue': d},
        String s => {'stringValue': s},
        DateTime t => {'timestampValue': t.toUtc().toIso8601String()},
        List l => {
            'arrayValue': {'values': l.map(encode).toList()}
          },
        Map m => {
            'mapValue': {'fields': encodeFields(m.cast<String, Object?>())}
          },
        _ => throw ArgumentError('Cannot store ${v.runtimeType} in Firestore'),
      };

  static Map<String, Object?> decodeFields(Map<String, dynamic>? fields) =>
      {for (final e in (fields ?? const {}).entries) e.key: decode(e.value as Map<String, dynamic>)};

  static Object? decode(Map<String, dynamic> v) {
    if (v.containsKey('stringValue')) return v['stringValue'] as String;
    if (v.containsKey('integerValue')) return int.parse('${v['integerValue']}');
    if (v.containsKey('doubleValue')) return (v['doubleValue'] as num).toDouble();
    if (v.containsKey('booleanValue')) return v['booleanValue'] as bool;
    if (v.containsKey('timestampValue')) {
      return DateTime.parse(v['timestampValue'] as String).toUtc();
    }
    if (v.containsKey('arrayValue')) {
      final values = (v['arrayValue'] as Map<String, dynamic>)['values'] as List?;
      return (values ?? const [])
          .map((e) => decode(e as Map<String, dynamic>))
          .toList();
    }
    if (v.containsKey('mapValue')) {
      return decodeFields(
          (v['mapValue'] as Map<String, dynamic>)['fields'] as Map<String, dynamic>?);
    }
    return null;
  }
}

/// Firestore over REST with an authenticated [http.Client] (service account).
class FirestoreRest implements DocStore {
  FirestoreRest(this._client, {required this.projectId});

  final http.Client _client;
  final String projectId;

  Uri _uri(String path, [Map<String, String>? query]) => Uri.https(
        'firestore.googleapis.com',
        '/v1/projects/$projectId/databases/(default)/documents/$path',
        query,
      );

  static String _idOf(String name) => name.substring(name.lastIndexOf('/') + 1);

  Never _fail(http.Response r, String what) =>
      throw FirestoreException(r.statusCode, r.body, what);

  @override
  Future<Map<String, Object?>?> get(String path) async {
    final r = await _client.get(_uri(path));
    if (r.statusCode == 404) return null;
    if (r.statusCode != 200) _fail(r, 'reading $path');
    final json = jsonDecode(r.body) as Map<String, dynamic>;
    return FirestoreCodec.decodeFields(json['fields'] as Map<String, dynamic>?);
  }

  @override
  Future<List<StoredDoc>> list(String collectionPath) async {
    final docs = <StoredDoc>[];
    String? page;
    do {
      final r = await _client.get(_uri(collectionPath, {
        'pageSize': '300',
        if (page != null) 'pageToken': page,
      }));
      if (r.statusCode == 404) return docs;
      if (r.statusCode != 200) _fail(r, 'listing $collectionPath');
      final json = jsonDecode(r.body) as Map<String, dynamic>;
      for (final d in (json['documents'] as List? ?? const [])) {
        final m = d as Map<String, dynamic>;
        docs.add(StoredDoc(_idOf(m['name'] as String),
            FirestoreCodec.decodeFields(m['fields'] as Map<String, dynamic>?)));
      }
      page = json['nextPageToken'] as String?;
    } while (page != null);
    return docs;
  }

  @override
  Future<void> set(String path, Map<String, Object?> data) async {
    final r = await _client.patch(_uri(path),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'fields': FirestoreCodec.encodeFields(data)}));
    if (r.statusCode != 200) _fail(r, 'writing $path');
  }

  @override
  Future<String> add(String collectionPath, Map<String, Object?> data) async {
    final r = await _client.post(_uri(collectionPath),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'fields': FirestoreCodec.encodeFields(data)}));
    if (r.statusCode != 200) _fail(r, 'adding to $collectionPath');
    return _idOf((jsonDecode(r.body) as Map<String, dynamic>)['name'] as String);
  }

  @override
  Future<void> delete(String path) async {
    final r = await _client.delete(_uri(path));
    if (r.statusCode != 200 && r.statusCode != 404) _fail(r, 'deleting $path');
  }
}

/// In-memory [DocStore] for tests and dry runs.
class MemoryDocStore implements DocStore {
  final docs = <String, Map<String, Object?>>{};
  var _next = 0;

  @override
  Future<Map<String, Object?>?> get(String path) async =>
      docs[path] == null ? null : Map.of(docs[path]!);

  @override
  Future<List<StoredDoc>> list(String collectionPath) async {
    final depth = collectionPath.split('/').length + 1;
    return [
      for (final e in docs.entries)
        if (e.key.startsWith('$collectionPath/') &&
            e.key.split('/').length == depth)
          StoredDoc(e.key.split('/').last, Map.of(e.value)),
    ];
  }

  @override
  Future<void> set(String path, Map<String, Object?> data) async =>
      docs[path] = Map.of(data);

  @override
  Future<String> add(String collectionPath, Map<String, Object?> data) async {
    final id = 'id${(_next++).toString().padLeft(6, '0')}';
    docs['$collectionPath/$id'] = Map.of(data);
    return id;
  }

  @override
  Future<void> delete(String path) async => docs.remove(path);
}
// Authored by: Moazzam Samoo
