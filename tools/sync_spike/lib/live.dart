import 'dart:io';

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:license_admin/license_admin.dart' show connectFirestore;
import 'package:showroom_firestore/showroom_firestore.dart' show FirestoreCodec;

import 'firestore_sync_store.dart';

/// One spike run on the real project, in its own scratch area
/// `sync_spike/run-<time>`. Uses the developer's service account from
/// %USERPROFILE%\.showroom_pulse\firebase-admin.json.
///
/// With FIRESTORE_EMULATOR_HOST (for example `127.0.0.1:8085`) it runs on
/// the local emulator instead (project `demo-showroom`, admin access), and
/// never touches the real project.
class LiveRun {
  LiveRun._(this.store, this._client, this.root);

  final FirestoreSyncStore store;
  final http.Client _client;
  final String root;

  static File get serviceAccount =>
      File('${Platform.environment['USERPROFILE']}/.showroom_pulse/firebase-admin.json');

  static String? get emulator => Platform.environment['FIRESTORE_EMULATOR_HOST'];

  static Future<LiveRun> start() async {
    final root = 'sync_spike/run-${DateTime.now().toUtc().millisecondsSinceEpoch}';
    final emu = emulator;
    if (emu != null && emu.isNotEmpty) {
      final client = _EmulatorAdmin(http.Client());
      return LiveRun._(
          FirestoreSyncStore(client, projectId: 'demo-showroom', root: root, host: 'http://$emu'), client, root);
    }
    final c = await connectFirestore(serviceAccount);
    return LiveRun._(FirestoreSyncStore(c.client, projectId: c.projectId, root: root), c.client, root);
  }

  /// The fields of `workspaces/<ws>` in this run's scratch area.
  Future<Map<String, Object?>> workspaceFields(String ws) async {
    final r = await _client.get(Uri.parse('${store.host}/v1/${store.docName(ws, '')}'));
    if (r.statusCode != 200) throw StateError('read $ws: ${r.statusCode} ${r.body}');
    return FirestoreCodec.decodeFields((jsonDecode(r.body) as Map)['fields'] as Map<String, dynamic>?);
  }

  /// Deletes everything the run wrote, checks nothing is left, closes.
  Future<int> cleanUp() async {
    final deleted = await store.deleteTouched();
    for (final ws in store.touched) {
      final left = await store.countLeft(ws);
      if (left != 0) throw StateError('Cleanup left $left documents in $ws');
    }
    _client.close();
    return deleted;
  }
}
/// The emulator's admin access: every request as `Bearer owner` (rules skipped).
class _EmulatorAdmin extends http.BaseClient {
  _EmulatorAdmin(this._inner);
  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers['Authorization'] = 'Bearer owner';
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}
// Authored by: Moazzam Samoo
