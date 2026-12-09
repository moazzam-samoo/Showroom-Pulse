import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/data/fixtures/sample_fixtures.dart';
import 'package:showroom_pulse_mobile/data/local_wipe.dart';
import 'package:showroom_pulse_mobile/data/models/subscription_info.dart';
import 'package:showroom_pulse_mobile/data/sync_status.dart';
import 'package:showroom_pulse_mobile/data/workspace_source.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';

/// Plan §B: one sync status for every chip, banner and empty state, from
/// the real conditions, first matching row wins.
void main() {
  final now = DateTime(2026, 12, 10, 18);
  final fresh = Heartbeat(pcSeenAt: now.subtract(const Duration(minutes: 5)), pcCloudOn: true, publishedSeq: 9);
  final ds = SampleFixtures.buildOwnerWorkspace();

  SyncStatus resolve(WorkspaceLoad? last,
          {bool hasCache = true, bool refreshing = false, Heartbeat? heartbeat, CloudPlanKind? plan}) =>
      SyncStatusResolver.resolve(
          last: last,
          hasCache: hasCache,
          refreshing: refreshing,
          now: now,
          heartbeat: heartbeat ?? fresh,
          plan: plan);

  test('row 1: member revoked ends the session as removed', () {
    final s = resolve(const Revoked());
    expect(s.ends, WipeEnd.removed);
    expect(s.planAttention, isFalse);
  });

  test('row 2: member, workspace or subscription gone ends the session as deleted', () {
    final s = resolve(const Deleted());
    expect(s.ends, WipeEnd.deleted);
  });

  test('row 3: no cache and the first pull running is loading', () {
    final s = resolve(null, hasCache: false, refreshing: true);
    expect((s.scenario, s.planAttention, s.ends, s.blocked), (SyncScenario.loading, false, null, null));
  });

  test('row 3a: no cache and an old PC, or no complete upload yet, is blocked loading', () {
    final old = resolve(const NeedsPcUpdate(null), hasCache: false);
    expect((old.scenario, old.blocked), (SyncScenario.loading, PcBlock.needsPcUpdate));
    final waiting = resolve(const WaitingFirstUpload(null), hasCache: false);
    expect((waiting.scenario, waiting.blocked), (SyncScenario.loading, PcBlock.waitingFirstUpload));
    final midPublish = resolve(const Incomplete(null), hasCache: false);
    expect((midPublish.scenario, midPublish.blocked), (SyncScenario.loading, PcBlock.waitingFirstUpload));
  });

  test('row 4: no cache and no network is offlineNoCache', () {
    final s = resolve(const Offline(null), hasCache: false);
    expect((s.scenario, s.planAttention), (SyncScenario.offlineNoCache, false));
  });

  test('row 4a: no cache and another failure is errorRetry', () {
    final s = resolve(const Failed('HTTP 503', null), hasCache: false);
    expect((s.scenario, s.planAttention), (SyncScenario.errorRetry, false));
  });

  test('row 5: cache and no network is offlineCached', () {
    final s = resolve(Offline(ds));
    expect((s.scenario, s.planAttention), (SyncScenario.offlineCached, false));
  });

  test('row 6: cache and another failure is errorRetry with the cache', () {
    final s = resolve(Failed('bad data', ds));
    expect((s.scenario, s.planAttention), (SyncScenario.errorRetry, false));
  });

  test('row 7: an expired or unpaid plan is synced with plan attention', () {
    for (final plan in [CloudPlanKind.expired, CloudPlanKind.unpaid]) {
      final s = resolve(Loaded(ds, fresh, null), plan: plan);
      expect((s.scenario, s.planAttention), (SyncScenario.synced, true), reason: plan.name);
    }
  });

  test('row 8: Cloud turned off on the PC', () {
    final off = Heartbeat(pcSeenAt: fresh.pcSeenAt, pcCloudOn: false, publishedSeq: 9);
    final s = resolve(Loaded(ds, off, null), heartbeat: off);
    expect((s.scenario, s.planAttention), (SyncScenario.cloudTurnedOff, false));
  });

  test('row 9: PC not seen for more than a day', () {
    final stale = Heartbeat(pcSeenAt: now.subtract(const Duration(hours: 25)), pcCloudOn: true, publishedSeq: 9);
    final s = resolve(Loaded(ds, stale, null), heartbeat: stale);
    expect((s.scenario, s.planAttention), (SyncScenario.staleOverOneDay, false));
  });

  test('row 10: pull OK is synced', () {
    final s = resolve(Loaded(ds, fresh, null), plan: CloudPlanKind.active);
    expect((s.scenario, s.planAttention, s.ends, s.blocked), (SyncScenario.synced, false, null, null));
  });

  test('expired plan wins over stale PC', () {
    final stale = Heartbeat(pcSeenAt: now.subtract(const Duration(days: 3)), pcCloudOn: true, publishedSeq: 9);
    final s = resolve(Loaded(ds, stale, null), heartbeat: stale, plan: CloudPlanKind.expired);
    expect((s.scenario, s.planAttention), (SyncScenario.synced, true));
  });

  test('a cache with an old PC keeps the data and asks to update the PC app', () {
    final s = resolve(NeedsPcUpdate(ds));
    expect((s.scenario, s.note), (SyncScenario.errorRetry, SyncNote.updatePcApp));
  });

  test('a cache with an upload stuck half way keeps the data and flags it', () {
    final s = resolve(Incomplete(ds, uploadStuck: true));
    expect((s.scenario, s.note), (SyncScenario.synced, SyncNote.uploadStuck));
  });

  test('while refreshing with a cache the chip keeps the last value', () {
    final s = resolve(Offline(ds), refreshing: true);
    expect(s.scenario, SyncScenario.offlineCached);
  });
}
// Authored by: Moazzam Samoo
