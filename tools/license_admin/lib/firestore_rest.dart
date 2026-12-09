import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:showroom_firestore/showroom_firestore.dart' show FirestoreCodec, FirestoreException;

export 'package:showroom_firestore/showroom_firestore.dart' show FirestoreCodec, FirestoreException;

/// A Firestore document: its id (last path segment) and decoded fields.
class StoredDoc {
  const StoredDoc(this.id, this.data);
  final String id;
  final Map<String, Object?> data;
}

/// A document read with its version (Firestore `updateTime`), so a later
/// write can refuse to overwrite a change made meanwhile.
class VersionedDoc {
  const VersionedDoc(this.data, this.version);
  final Map<String, Object?> data;
  final String version;
}

/// One write of an all-or-nothing [DocStore.commit].
class DocWrite {
  /// Creates or fully replaces [path]. With [ifVersion], only if the
  /// document is still at that version; with [mustNotExist], only if it is
  /// not there yet.
  const DocWrite.set(this.path, Map<String, Object?> this.data, {this.ifVersion, this.mustNotExist = false});

  /// Deletes [path] (with [ifVersion]: only if still at that version).
  const DocWrite.delete(this.path, {this.ifVersion})
      : data = null,
        mustNotExist = false;

  final String path;

  /// null for a delete.
  final Map<String, Object?>? data;
  final String? ifVersion;
  final bool mustNotExist;
}

/// The few Firestore operations the license tools need. Paths are relative
/// to the database root, e.g. `showrooms/abc` or `showrooms/abc/history`.
abstract interface class DocStore {
  Future<Map<String, Object?>?> get(String path);
  Future<List<StoredDoc>> list(String collectionPath);

  /// Creates or fully replaces the document.
  Future<void> set(String path, Map<String, Object?> data);

  /// Changes only [fields] of a document that exists; the other fields are
  /// left as they are and are not sent (a receipt picture, for example).
  Future<void> update(String path, Map<String, Object?> fields);

  /// Creates a document with a generated id and returns the id.
  Future<String> add(String collectionPath, Map<String, Object?> data);

  /// Deletes the document; a missing document is not an error.
  Future<void> delete(String path);

  /// The document with its version, or null.
  Future<VersionedDoc?> read(String path);

  /// Applies every write or none. False when a precondition failed (a
  /// document changed or appeared meanwhile): then nothing was written.
  Future<bool> commit(List<DocWrite> writes);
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
  Future<void> update(String path, Map<String, Object?> fields) async {
    final r = await _client.patch(
        Uri.https('firestore.googleapis.com', '/v1/$_root/documents/$path', {
          'updateMask.fieldPaths': fields.keys.toList(),
          'currentDocument.exists': 'true',
        }),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'fields': FirestoreCodec.encodeFields(fields)}));
    if (r.statusCode != 200) _fail(r, 'updating $path');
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

  String get _root => 'projects/$projectId/databases/(default)';

  @override
  Future<VersionedDoc?> read(String path) async {
    final r = await _client.get(_uri(path));
    if (r.statusCode == 404) return null;
    if (r.statusCode != 200) _fail(r, 'reading $path');
    final json = jsonDecode(r.body) as Map<String, dynamic>;
    return VersionedDoc(
        FirestoreCodec.decodeFields(json['fields'] as Map<String, dynamic>?), json['updateTime'] as String);
  }

  @override
  Future<bool> commit(List<DocWrite> writes) async {
    Map<String, Object?>? precondition(DocWrite w) => w.ifVersion != null
        ? {'updateTime': w.ifVersion}
        : w.mustNotExist
            ? {'exists': false}
            : null;
    final body = {
      'writes': [
        for (final w in writes)
          {
            if (w.data == null)
              'delete': '$_root/documents/${w.path}'
            else
              'update': {'name': '$_root/documents/${w.path}', 'fields': FirestoreCodec.encodeFields(w.data!)},
            if (precondition(w) != null) 'currentDocument': precondition(w),
          },
      ],
    };
    final r = await _client.post(
        Uri.https('firestore.googleapis.com', '/v1/$_root/documents:commit'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode(body));
    if (r.statusCode == 200) return true;
    final failedPrecondition = r.statusCode == 409 ||
        r.statusCode == 404 ||
        (r.statusCode == 400 && r.body.contains('FAILED_PRECONDITION'));
    if (failedPrecondition) return false;
    _fail(r, 'committing ${writes.map((w) => w.path).join(', ')}');
  }
}

/// In-memory [DocStore] for tests and dry runs.
class MemoryDocStore implements DocStore {
  final docs = <String, Map<String, Object?>>{};
  final _versions = <String, int>{};
  var _next = 0;
  var _clock = 0;

  void _touch(String path) => _versions[path] = ++_clock;

  @override
  Future<VersionedDoc?> read(String path) async =>
      docs[path] == null ? null : VersionedDoc(Map.of(docs[path]!), 'v${_versions[path] ?? 0}');

  @override
  Future<bool> commit(List<DocWrite> writes) async {
    for (final w in writes) {
      final there = docs.containsKey(w.path);
      if (w.mustNotExist && there) return false;
      if (w.ifVersion != null && (!there || 'v${_versions[w.path] ?? 0}' != w.ifVersion)) return false;
    }
    for (final w in writes) {
      if (w.data == null) {
        docs.remove(w.path);
      } else {
        docs[w.path] = Map.of(w.data!);
      }
      _touch(w.path);
    }
    return true;
  }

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
  Future<void> set(String path, Map<String, Object?> data) async {
    docs[path] = Map.of(data);
    _touch(path);
  }

  @override
  Future<void> update(String path, Map<String, Object?> fields) async {
    final d = docs[path];
    if (d == null) throw StateError('No document at $path');
    d.addAll(fields);
    _touch(path);
  }

  @override
  Future<String> add(String collectionPath, Map<String, Object?> data) async {
    final id = 'id${(_next++).toString().padLeft(6, '0')}';
    docs['$collectionPath/$id'] = Map.of(data);
    _touch('$collectionPath/$id');
    return id;
  }

  @override
  Future<void> delete(String path) async {
    docs.remove(path);
    _touch(path);
  }
}
// Authored by: Moazzam Samoo
