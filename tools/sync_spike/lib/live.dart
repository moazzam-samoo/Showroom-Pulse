import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:license_admin/license_admin.dart' show connectFirestore;

import 'firestore_sync_store.dart';

/// One spike run on the real project, in its own scratch area
/// `sync_spike/run-<time>`. Uses the developer's service account from
/// %USERPROFILE%\.showroom_pulse\firebase-admin.json.
class LiveRun {
  LiveRun._(this.store, this._client, this.root);

  final FirestoreSyncStore store;
  final http.Client _client;
  final String root;

  static File get serviceAccount =>
      File('${Platform.environment['USERPROFILE']}/.showroom_pulse/firebase-admin.json');

  static Future<LiveRun> start() async {
    final c = await connectFirestore(serviceAccount);
    final root = 'sync_spike/run-${DateTime.now().toUtc().millisecondsSinceEpoch}';
    return LiveRun._(FirestoreSyncStore(c.client, projectId: c.projectId, root: root), c.client, root);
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
// Authored by: Moazzam Samoo
