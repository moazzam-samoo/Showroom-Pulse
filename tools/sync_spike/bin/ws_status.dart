import 'dart:io';

import 'package:license_admin/license_admin.dart' show connectFirestore;
import 'package:sync_spike/live.dart';

/// Read only: the heartbeat and status fields of `workspaces/<ws>` (plan
/// Task 1b owner check) and its paired phones. Never the records, never a write.
///
///   dart run bin/ws_status.dart            every workspace
///   dart run bin/ws_status.dart ws-abc     one workspace
Future<void> main(List<String> args) async {
  final c = await connectFirestore(LiveRun.serviceAccount);
  try {
    final docs = await c.store.list('workspaces');
    final now = DateTime.now().toUtc();
    for (final d in docs) {
      if (args.isNotEmpty && !args.contains(d.id)) continue;
      final seen = d.data['pcSeenAt'];
      final ago = seen is DateTime ? ' (${now.difference(seen.toUtc()).inSeconds} s ago)' : '';
      stdout.writeln('${d.id}: changeSeq=${d.data['changeSeq']} publishedSeq=${d.data['publishedSeq']} '
          'pcCloudOn=${d.data['pcCloudOn']} pcSeenAt=$seen$ago proofState=${d.data['proofState']}');
      for (final m in await c.store.list('workspaces/${d.id}/members')) {
        stdout.writeln('  phone ${m.id}: ${m.data['name']} ${m.data['status']} pairedAt=${m.data['pairedAt']} revokedBy=${m.data['revokedBy']} revokedAt=${m.data['revokedAt']}');
      }
    }
  } finally {
    c.client.close();
  }
}
// Authored by: Moazzam Samoo
