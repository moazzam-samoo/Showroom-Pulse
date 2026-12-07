import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:isar_community/isar.dart';
import 'package:showroom_sync/showroom_sync.dart';
import 'package:tahir_showroom/app/data/models/publish_state.dart';
import 'package:tahir_showroom/app/data/models/sync_key.dart';
import 'package:tahir_showroom/app/features/sync/domain/cloud_records.dart';

/// How a publish run ended.
enum PublishStatus {
  /// Everything is in the cloud.
  synced,

  /// No connection: the next run sends the rest.
  offline,

  /// The cloud kept changing during the run: run again soon. Not synced.
  retryLater,

  /// Two rows of one table share a uid; nothing was sent (the startup
  /// repair fixes this).
  duplicateIds,

  /// The data was restored (backup, checkpoint) or reset. Nothing is sent
  /// until the owner looks and releases the hold, so older data never
  /// overwrites the cloud by itself.
  heldAfterRestore,
}

/// Result of one publish run.
class PublishRun {
  const PublishRun({this.published = 0, this.deleted = 0, required this.status, this.holdReason});
  final int published;
  final int deleted;
  final PublishStatus status;

  /// Why the publish is held (`backup restore`, `checkpoint restore`, `factory reset`).
  final String? holdReason;

  bool get synced => status == PublishStatus.synced;
  bool get offline => status == PublishStatus.offline;

  @override
  String toString() => 'PublishRun($status, published: $published, deleted: $deleted)';
}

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
  Publisher(this.isar, this.store,
      {required this.workspace, this.chunkSize = 400, this.holdMarker, WorkspaceStatusWriter? heartbeat})
      : heartbeat = heartbeat ?? (store is WorkspaceStatusWriter ? store as WorkspaceStatusWriter : null);

  final Isar isar;
  final SyncStore store;
  final String workspace;

  /// Records per Firestore transaction (the limit is 500 writes).
  final int chunkSize;

  /// `FileService.cloudPublishHoldMarker`: present after a restore or reset.
  final File? holdMarker;

  /// Where the heartbeat goes (plan Task 1b): the store itself when it can.
  final WorkspaceStatusWriter? heartbeat;

  /// One run at a time per database and workspace: a second run waits, so
  /// an older snapshot can never land after a newer one.
  static final _running = <String, Future<void>>{};

  /// The owner looked at the restored data and lets it go to the cloud.
  static Future<void> releaseHold(File marker) async {
    if (await marker.exists()) await marker.delete();
  }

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
    final key = '${isar.name}|$workspace';
    final previous = _running[key] ?? Future<void>.value();
    final done = Completer<void>();
    _running[key] = done.future;
    try {
      await previous;
      return await _run();
    } finally {
      done.complete();
      if (identical(_running[key], done.future)) _running.remove(key);
    }
  }

  Future<PublishRun> _run() async {
    final marker = holdMarker;
    if (marker != null && await marker.exists()) {
      return PublishRun(status: PublishStatus.heldAfterRestore, holdReason: (await marker.readAsString()).trim());
    }
    var published = 0;
    var deleted = 0;
    try {
      for (var attempt = 0; attempt < 2; attempt++) {
        try {
          final r = await _round();
          await _beat();
          return PublishRun(
              published: published + r.published, deleted: deleted + r.deleted, status: PublishStatus.synced);
        } on _Partial catch (p) {
          published += p.published;
          deleted += p.deleted;
          if (p.cause is! SeqConflictException) rethrow;
          // Someone else (or our own lost reply) moved the cloud: compare again.
        }
      }
      return PublishRun(published: published, deleted: deleted, status: PublishStatus.retryLater);
    } on _Partial catch (p) {
      if (p.cause is SyncNetworkException) {
        return PublishRun(published: published, deleted: deleted, status: PublishStatus.offline);
      }
      throw p.cause;
    } on SyncNetworkException {
      return PublishRun(published: published, deleted: deleted, status: PublishStatus.offline);
    } on _DuplicateIds {
      return const PublishRun(status: PublishStatus.duplicateIds);
    }
  }

  Future<({int published, int deleted})> _round() async {
    final snapshot = await CloudRecords.snapshot(isar);
    final keys = <String>{};
    for (final r in snapshot) {
      if (!keys.add(r.key)) throw _DuplicateIds();
    }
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

  /// After a complete round: the phone applies copies up to `publishedSeq`
  /// only. A failed heartbeat never fails the publish; the next run writes it.
  Future<void> _beat() async {
    final h = heartbeat;
    if (h == null) return;
    try {
      final seq = (await isar.publishStates.get(1))?.lastSeq;
      await h.writeHeartbeat(workspace, publishedSeq: seq == null || seq < 0 ? null : seq);
    } on Object catch (e) {
      debugPrint('Cloud heartbeat not written: $e');
    }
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

class _DuplicateIds implements Exception {}

/// A round stopped after sending some chunks.
class _Partial implements Exception {
  _Partial(this.published, this.deleted, this.cause);
  final int published;
  final int deleted;
  final Object cause;
}
// Authored by: Moazzam Samoo
