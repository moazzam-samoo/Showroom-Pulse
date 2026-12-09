import 'package:flutter/foundation.dart';
import 'package:showroom_firestore/showroom_firestore.dart';
import 'package:showroom_sync/showroom_sync.dart';

import '../app_clock.dart';
import '../fixtures/fixture_ledger_builder.dart';
import '../local_wipe.dart';
import '../workspace_source.dart';
import 'record_cache.dart';
import 'record_mapper.dart';

/// Reads one document (`workspaces/ws-1/members/<uid>`); null when it does
/// not exist. [FirestoreDocs.get] in the app.
typedef DocReader = Future<Map<String, Object?>?> Function(String path);

/// The owner's showroom from the cloud, applied only as complete copies
/// (plan §A).
class CloudWorkspaceSource implements WorkspaceSource {
  CloudWorkspaceSource({
    required this.workspace,
    required this.uid,
    required SyncStore store,
    required DocReader readDoc,
    required RecordCache cache,
    required AppClock clock,
    Future<void> Function(Duration)? wait,
    int Function()? generation,
  })  : _store = store,
        _read = readDoc,
        _cache = cache,
        _clock = clock,
        _wait = wait ?? ((d) => Future<void>.delayed(d)),
        _generation = generation ?? (() => LocalWipe.generation);

  final String workspace;
  final String uid;
  final SyncStore _store;
  final DocReader _read;
  final RecordCache _cache;
  final AppClock _clock;
  final Future<void> Function(Duration) _wait;
  final int Function() _generation;

  static const pageSize = 500;
  static const tries = 3;
  static const retryAfter = Duration(seconds: 30);
  static const stuckAfter = Duration(minutes: 15);

  String get _wsPath => 'workspaces/$workspace';

  WorkspaceDataset _map(CacheSnapshot s) => RecordMapper.toDataset(s.records.values.toList(),
      workspace: workspace, heartbeat: s.heartbeat, clock: _clock, subscription: s.subscription);

  Future<CacheSnapshot?> _snapshot() async {
    final s = await _cache.load();
    return s != null && s.workspace == workspace ? s : null;
  }

  @override
  Future<WorkspaceDataset?> cached() async {
    final s = await _snapshot();
    return s == null ? null : _map(s);
  }

  @override
  Future<WorkspaceLoad> refresh() async {
    final generation = _generation();
    final saved = await _snapshot();
    final cached = saved == null ? null : _map(saved);
    try {
      return await _refresh(generation, saved, cached);
    } on SyncNetworkException catch (e) {
      debugPrint('Workspace refresh: ${e.message} (status ${e.status})');
      // A busy or failing server answered: that is not "offline" (§B 4a/6).
      return e.status == null ? Offline(cached) : Failed(e.message, cached);
    } on PermissionDeniedException {
      return const Revoked();
    } catch (e) {
      debugPrint('Workspace refresh failed: $e');
      return Failed('$e', cached);
    }
  }

  /// The PC heartbeat (`pcSeenAt`) that moved this much refreshes the chip.
  static const heartbeatStep = Duration(minutes: 5);

  @override
  Future<bool> hasNews() async {
    final saved = await _snapshot();
    if (saved == null || saved.schemaVersion < CacheSnapshot.currentSchemaVersion) return true;
    try {
      final doc = await _read(_wsPath);
      if (doc == null) return true;
      final now = Heartbeat.fromDoc(doc);
      final was = saved.heartbeat;
      final published = now.publishedSeq;
      final seen = now.pcSeenAt, wasSeen = was.pcSeenAt;
      return (published != null && published != saved.appliedSeq) ||
          now.pcCloudOn != was.pcCloudOn ||
          now.proofState != was.proofState ||
          (seen != null && (wasSeen == null || seen.difference(wasSeen) >= heartbeatStep));
    } on SyncNetworkException {
      return false;
    } catch (_) {
      return true;
    }
  }

  Future<WorkspaceLoad> _refresh(int generation, CacheSnapshot? saved, WorkspaceDataset? cached) async {
    // 1. This phone's member doc.
    final member = await _read('$_wsPath/members/$uid');
    if (member == null) return const Deleted();
    if (member['status'] == 'revoked') return const Revoked();

    var appliedSeq = saved?.appliedSeq ?? 0;
    var records = saved?.records ?? const <String, SyncRecord>{};
    final rebuild = saved != null && saved.schemaVersion < CacheSnapshot.currentSchemaVersion;
    Heartbeat? heartbeat;
    var complete = false;

    for (var attempt = 1; attempt <= tries; attempt++) {
      // 2. The workspace doc, before the records.
      final before = await _read(_wsPath);
      if (before == null) return const Deleted();
      heartbeat = Heartbeat.fromDoc(before);
      final published = heartbeat.publishedSeq;
      if (published == null) {
        return heartbeat.pcSeenAt == null ? NeedsPcUpdate(cached) : WaitingFirstUpload(cached);
      }
      final changeSeq1 = heartbeat.changeSeq ?? 0;
      if (!rebuild && published == appliedSeq) {
        complete = true; // nothing new that is complete: keep the last copy
        break;
      }
      if (changeSeq1 == published) {
        // 3. Pull into a staging copy; the cache on disk is not touched.
        // Older snapshots omitted profit amounts. Keep that snapshot available
        // until the complete replacement has been verified.
        final staging = rebuild ? <String, SyncRecord>{} : Map<String, SyncRecord>.of(records);
        var seq = rebuild ? 0 : appliedSeq;
        while (true) {
          final page = await _store.changesAfter(workspace, seq, limit: pageSize);
          for (final r in page) {
            if (r.deleted) {
              staging.remove(r.key);
            } else {
              final data = RecordMapper.slim(r);
              if (data == null) continue;
              staging[r.key] = SyncRecord(type: r.type, uid: r.uid, branchId: r.branchId, data: data, seq: r.seq);
            }
            if (r.seq > seq) seq = r.seq;
          }
          if (page.length < pageSize) break;
        }
        // 4. The workspace doc again: apply only an unmoved, complete copy.
        final after = await _read(_wsPath);
        if (after == null) return const Deleted();
        final changeSeq2 = Heartbeat.fromDoc(after).changeSeq ?? 0;
        if (changeSeq2 == published && seq <= published) {
          records = staging;
          appliedSeq = published;
          complete = true;
          break;
        }
      }
      if (attempt < tries) await _wait(retryAfter);
    }

    // 5. The subscription.
    final subscription = await _read('subscriptions/$workspace');
    if (subscription != null &&
        (subscription['deleting'] == true ||
            (subscription['deletedAt'] is String && (subscription['deletedAt'] as String).isNotEmpty))) {
      return const Deleted();
    }

    // Stuck upload: the PC's last upload has not finished for 15 minutes.
    final hb = heartbeat!;
    final behind = (hb.changeSeq ?? 0) != hb.publishedSeq;
    final behindSince = behind ? (saved?.behindSince ?? _clock.now()) : null;
    final stuck = behindSince != null && _clock.now().difference(behindSince) >= stuckAfter;

    // 6. The session may have ended while this ran: then save nothing.
    if (_generation() != generation) return const Discarded();

    if (!complete && saved == null) return Incomplete(null, uploadStuck: stuck);
    final plan = subscription == null ? null : <String, Object?>{
      for (final key in ['trialEndsAt', 'deleteAt', 'paidUntil', 'deletedAt', 'planName', 'paymentPending', 'period', 'phones'])
        if (subscription.containsKey(key)) key: subscription[key],
    };
    final next = CacheSnapshot(
      workspace: workspace,
      appliedSeq: appliedSeq,
      heartbeat: hb,
      subscription: plan,
      records: records,
      behindSince: behindSince,
      schemaVersion: complete ? CacheSnapshot.currentSchemaVersion : saved!.schemaVersion,
    );
    await _cache.save(next);
    if (_generation() != generation) {
      await _cache.clear();
      return const Discarded();
    }
    final dataset = _map(next);
    if (!complete) return Incomplete(dataset, uploadStuck: stuck);
    return Loaded(dataset, hb, plan, uploadStuck: stuck);
  }
}
// Authored by: Moazzam Samoo
