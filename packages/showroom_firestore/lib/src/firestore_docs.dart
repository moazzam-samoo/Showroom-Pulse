import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:showroom_sync/showroom_sync.dart';

import 'codec.dart';

/// The rules refused the call (403): a revoked phone, a deleted workspace or
/// a login without access.
class PermissionDeniedException implements Exception {
  const PermissionDeniedException(this.what);
  final String what;
  @override
  String toString() => 'PermissionDeniedException: $what';
}

/// One Firestore document over REST: read it, or update some of its fields.
/// [path] is relative to the database root (`workspaces/ws-1/members/u1`).
///
/// Network trouble (no connection, timeout, 429/5xx) is a
/// [SyncNetworkException], like the sync store. Each reply's `Date` header
/// goes to [onServerDate], so the phone can correct a wrong clock.
class FirestoreDocs {
  FirestoreDocs(this._client, {required this.projectId, this.onServerDate});

  final http.Client _client;
  final String projectId;
  final void Function(DateTime utc)? onServerDate;

  String get _db => 'projects/$projectId/databases/(default)/documents';
  Uri _url(String name, [String verb = '']) =>
      Uri.parse('https://firestore.googleapis.com/v1/$name$verb');

  Future<http.Response> _call(Future<http.Response> Function() send, String what) async {
    final http.Response r;
    try {
      r = await send().timeout(const Duration(seconds: 30));
    } on SocketException catch (e) {
      throw SyncNetworkException('$what: $e');
    } on http.ClientException catch (e) {
      throw SyncNetworkException('$what: $e');
    } on TimeoutException {
      throw SyncNetworkException('$what: timed out');
    }
    final date = r.headers['date'];
    if (date != null && onServerDate != null) {
      try {
        onServerDate!(HttpDate.parse(date));
      } catch (_) {}
    }
    if (const {429, 500, 502, 503, 504}.contains(r.statusCode)) {
      throw SyncNetworkException.http('$what: HTTP ${r.statusCode}', r.statusCode);
    }
    if (r.statusCode == 403) throw PermissionDeniedException(what);
    return r;
  }

  /// The document's fields and its version, or null when it does not exist.
  Future<({Map<String, Object?> data, String updateTime})?> get(String path) async {
    final what = 'read $path';
    final r = await _call(() => _client.get(_url('$_db/$path')), what);
    if (r.statusCode == 404) return null;
    if (r.statusCode != 200) throw FirestoreException(r.statusCode, r.body, what);
    final doc = jsonDecode(r.body) as Map<String, dynamic>;
    return (
      data: FirestoreCodec.decodeFields(doc['fields'] as Map<String, dynamic>?),
      updateTime: doc['updateTime'] as String? ?? '',
    );
  }

  /// Sets [fields] (only those) and [serverTime] fields to the server's time,
  /// in one commit. With [mustExist] the write fails if the document is gone.
  Future<void> update(String path, Map<String, Object?> fields,
      {List<String> serverTime = const [], bool mustExist = true}) async {
    final what = 'update $path';
    final write = <String, Object?>{
      'update': {'name': '$_db/$path', 'fields': FirestoreCodec.encodeFields(fields)},
      'updateMask': {'fieldPaths': fields.keys.toList()},
      if (mustExist) 'currentDocument': {'exists': true},
      if (serverTime.isNotEmpty)
        'updateTransforms': [
          for (final f in serverTime) {'fieldPath': f, 'setToServerValue': 'REQUEST_TIME'}
        ],
    };
    final r = await _call(
        () => _client.post(_url(_db, ':commit'),
            headers: {'content-type': 'application/json'},
            body: jsonEncode({
              'writes': [write]
            })),
        what);
    if (r.statusCode != 200) throw FirestoreException(r.statusCode, r.body, what);
  }
}
// Authored by: Moazzam Samoo
