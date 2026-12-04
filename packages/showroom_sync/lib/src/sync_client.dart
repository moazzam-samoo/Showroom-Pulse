import 'dart:async';

import 'device_state.dart';
import 'model.dart';
import 'sync_store.dart';

/// One device's side of sync: sends its outbox and pulls changes.
class SyncClient {
  SyncClient(this.store, {required this.workspace, required this.outbox, required this.cursor});

  final SyncStore store;
  final String workspace;
  final Outbox outbox;
  final SyncCursor cursor;

  /// Sends unsent commands oldest first. Stops at the first network error so
  /// the order is kept; the rest go next time. A command the store already
  /// has (a retry after a lost reply) counts as sent.
  Future<({int sent, bool offline})> push() async {
    var sent = 0;
    for (final c in await outbox.pending()) {
      try {
        await store.createCommand(workspace, c);
      } on SyncNetworkException {
        return (sent: sent, offline: true);
      }
      await outbox.markSent(c.uid);
      sent++;
    }
    return (sent: sent, offline: false);
  }

  /// Fetches records changed since the saved cursor, page by page, hands
  /// each page to [apply], then saves the cursor. A page is applied before
  /// the cursor moves, so a cut connection repeats at most one page, and
  /// applying a record again is harmless (it overwrites by key). Returns the
  /// number of records received. Throws [SyncNetworkException] if cut off.
  Future<int> pull(FutureOr<void> Function(List<SyncRecord> page) apply,
      {int pageSize = 500, Set<String>? branches}) async {
    var seq = await cursor.read();
    var total = 0;
    while (true) {
      final page = await store.changesAfter(workspace, seq, limit: pageSize, branches: branches);
      if (page.isEmpty) break;
      await apply(page);
      seq = page.last.seq;
      await cursor.write(seq);
      total += page.length;
      if (page.length < pageSize) break;
    }
    return total;
  }
}
// Authored by: Moazzam Samoo
