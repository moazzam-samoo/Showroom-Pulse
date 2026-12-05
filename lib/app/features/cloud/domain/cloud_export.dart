import 'dart:convert';
import 'dart:io';

import 'package:showroom_sync/showroom_sync.dart';

/// Screen 5's **Export data**: the whole online copy in one JSON file, so
/// the owner always has what the cloud holds (plan §4.6).
class CloudExport {
  CloudExport(this.store, {required this.workspace, this.pageSize = 500});

  final SyncStore store;
  final String workspace;
  final int pageSize;

  /// Every record in the cloud, the latest version of each.
  static Future<List<SyncRecord>> readAll(SyncStore store, String workspace, {int pageSize = 500}) async {
    final latest = <String, SyncRecord>{};
    var after = 0;
    while (true) {
      final page = await store.changesAfter(workspace, after, limit: pageSize);
      // A short page does not mean the end (a store may filter); only an
      // empty one does.
      if (page.isEmpty) break;
      for (final r in page) {
        latest['${r.type}/${r.uid}'] = r;
        if (r.seq > after) after = r.seq;
      }
    }
    return latest.values.toList();
  }

  /// Writes the file; returns the number of records.
  Future<int> writeTo(File file, {DateTime? now}) async {
    final records = await readAll(store, workspace, pageSize: pageSize);
    await file.writeAsString(
      const JsonEncoder.withIndent(' ').convert({
        'workspace': workspace,
        'exportedAt': (now ?? DateTime.now()).toIso8601String(),
        'records': [
          for (final r in records)
            {'type': r.type, 'uid': r.uid, 'branchId': r.branchId, 'seq': r.seq, 'deleted': r.deleted, 'data': r.data},
        ],
      }),
      flush: true,
    );
    return records.length;
  }
}
// Authored by: Moazzam Samoo
