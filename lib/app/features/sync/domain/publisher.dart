import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:isar_community/isar.dart';
import 'package:showroom_sync/showroom_sync.dart';
import 'package:tahir_showroom/app/data/models/publish_state.dart';
import 'package:tahir_showroom/app/data/models/sync_key.dart';
import 'package:tahir_showroom/app/features/sync/domain/cloud_records.dart';

/// Result of one publish round.
typedef PublishRun = ({int published, int deleted, bool offline});

/// R1: the branch PC publishes its data for the owner's phone. Each round
/// sends only the records that differ from what it last published
/// ([PublishedRecord]); rows that are gone become tombstones.
///
/// Before sending it reads the cloud `changeSeq` (one read). If that is not
/// the `lastSeq` this PC remembers (restore, checkpoint, a lost reply, a
/// new PC), it first reads what the cloud holds and compares with that, so
/// it never skips a change and never sends one twice. Records go in chunks;
/// each sent chunk is remembered at once, so a cut connection resumes.
class Publisher {
  Publisher(this.isar, this.store, {required this.workspace, this.chunkSize = 400});

  final Isar isar;
  final SyncStore store;
  final String workspace;

  /// Records per Firestore transaction (the limit is 500 writes).
  final int chunkSize;

  /// The content hash the publisher compares, the same for a record read
  /// back from the cloud.
  static String hashOf(SyncRecord r) =>
      sha256.convert(utf8.encode(jsonEncode(_canonical([r.type, r.branchId, r.deleted, r.data])))).toString();

  static Object? _canonical(Object? v) => switch (v) {
        Map m => {for (final k in (m.keys.map((k) => '$k').toList()..sort())) k: _canonical(m[k])},
        List l => l.map(_canonical).toList(),
        _ => v,
      };

  Future<PublishRun> run() async {
    var published = 0;
    var deleted = 0;
    try {
      for (var attempt = 0; attempt < 2; attempt++) {
        try {
          final r = await _round();
          return (published: published + r.published, deleted: deleted + r.deleted, offline: false);
        } on _Partial catch (p) {
          published += p.published;
          deleted += p.deleted;
          if (p.cause is! SeqConflictException) rethrow;
          // Someone else (or our own lost reply) moved the cloud: compare again.
        }
      }
      return (published: published, deleted: deleted, offline: false);
    } on _Partial catch (p) {
      if (p.cause is SyncNetworkException) return (published: published, deleted: deleted, offline: true);
      throw p.cause;
    } on SyncNetworkException {
      return (published: published, deleted: deleted, offline: true);
    }
  }

  Future<({int published, int deleted})> _round() async {
    final snapshot = await CloudRecords.snapshot(isar);
    var state = await isar.publishStates.get(1);
    if (state == null || state.workspace != workspace) {
      state = PublishState()
        ..workspace = workspace
        ..lastSeq = -1; // unknown: compare with the cloud
      await isar.writeTxn(() async {
        await isar.publishedRecords.clear();
        await isar.publishStates.put(state!);
      });
    }

    final cloudSeq = await store.changeSeq(workspace);
    if (cloudSeq != state.lastSeq) {
      await _adoptCloud(cloudSeq);
      state = (await isar.publishStates.get(1))!;
    }

    final known = {for (final p in await isar.publishedRecords.where().findAll()) p.key: p};
    final changes = <SyncRecord>[];
    final seen = <String>{};
    for (final r in snapshot) {
      seen.add(r.key);
      if (known[r.key]?.hash != hashOf(r)) changes.add(r);
    }
    // Only this PC's own branches: a record another branch published is never
    // deleted here just because this PC does not have it.
    final ownBranches = {SyncKeys.branchId, for (final r in snapshot) r.branchId};
    var tombstones = 0;
    for (final p in known.values) {
      if (!seen.contains(p.key) && !p.deleted && ownBranches.contains(p.branchId)) {
        changes.add(SyncRecord(type: p.type, uid: p.uid, branchId: p.branchId, data: const {}, deleted: true));
        tombstones++;
      }
    }

    var sent = 0;
    var sentTombstones = 0;
    var lastSeq = state.lastSeq;
    for (var i = 0; i < changes.length; i += chunkSize) {
      final chunk = changes.sublist(i, i + chunkSize > changes.length ? changes.length : i + chunkSize);
      try {
        lastSeq = await store.publish(workspace, chunk, afterSeq: lastSeq);
      } on Object catch (e) {
        throw _Partial(sent, sentTombstones, e);
      }
      await _remember(chunk, lastSeq);
      sent += chunk.length;
      sentTombstones += chunk.where((r) => r.deleted).length;
    }
    assert(sentTombstones == tombstones);
    return (published: sent, deleted: sentTombstones);
  }

  /// Replaces the local publish state with what the cloud holds now.
  Future<void> _adoptCloud(int cloudSeq) async {
    final cloud = <PublishedRecord>[];
    var after = 0;
    while (true) {
      final page = await store.changesAfter(workspace, after, limit: 500);
      for (final r in page) {
        cloud.add(PublishedRecord.of(
            key: r.key, type: r.type, uid: r.uid, branchId: r.branchId, hash: hashOf(r), deleted: r.deleted));
      }
      if (page.length < 500) break;
      after = page.last.seq;
    }
    await isar.writeTxn(() async {
      await isar.publishedRecords.clear();
      await isar.publishedRecords.putAll(cloud);
      await isar.publishStates.put(PublishState()
        ..workspace = workspace
        ..lastSeq = cloudSeq);
    });
  }

  Future<void> _remember(List<SyncRecord> chunk, int lastSeq) => isar.writeTxn(() async {
        await isar.publishedRecords.putAll([
          for (final r in chunk)
            PublishedRecord.of(
                key: r.key, type: r.type, uid: r.uid, branchId: r.branchId, hash: hashOf(r), deleted: r.deleted),
        ]);
        await isar.publishStates.put(PublishState()
          ..workspace = workspace
          ..lastSeq = lastSeq);
      });
}

/// A round stopped after sending some chunks.
class _Partial implements Exception {
  _Partial(this.published, this.deleted, this.cause);
  final int published;
  final int deleted;
  final Object cause;
}
// Authored by: Moazzam Samoo
