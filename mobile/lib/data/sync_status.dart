import '../state/app_scenarios.dart';
import 'local_wipe.dart';
import 'models/subscription_info.dart';
import 'workspace_source.dart';

/// Why the phone cannot show data yet (§A, no cache).
enum PcBlock { needsPcUpdate, waitingFirstUpload }

/// An extra note for the chip or Alerts while cached data is shown.
enum SyncNote { updatePcApp, uploadStuck }

class SyncStatus {
  const SyncStatus(this.scenario, {this.planAttention = false, this.ends, this.blocked, this.note});

  final SyncScenario scenario;

  /// The plan is expired or unpaid (Settings card red, a plan alert).
  final bool planAttention;

  /// Rows 1–2: the session ends and everything local is wiped at once.
  final WipeEnd? ends;

  /// Row 3a: no cache and the PC cannot give a complete copy yet.
  final PcBlock? blocked;
  final SyncNote? note;
}

/// Plan §B: the first matching row, top to bottom.
abstract final class SyncStatusResolver {
  static const staleAfter = Duration(hours: 24);

  static SyncStatus resolve({
    required WorkspaceLoad? last,
    required bool hasCache,
    required bool refreshing,
    required DateTime now,
    Heartbeat? heartbeat,
    CloudPlanKind? plan,
  }) {
    // Rows 1–2.
    if (last is Revoked) return const SyncStatus(SyncScenario.onlineCopyDeleted, ends: WipeEnd.removed);
    if (last is Deleted) return const SyncStatus(SyncScenario.onlineCopyDeleted, ends: WipeEnd.deleted);

    if (!hasCache) {
      return switch (last) {
        NeedsPcUpdate() => const SyncStatus(SyncScenario.loading, blocked: PcBlock.needsPcUpdate),
        WaitingFirstUpload() || Incomplete() =>
          const SyncStatus(SyncScenario.loading, blocked: PcBlock.waitingFirstUpload),
        Offline() => const SyncStatus(SyncScenario.offlineNoCache),
        Failed() => const SyncStatus(SyncScenario.errorRetry),
        _ => const SyncStatus(SyncScenario.loading), // row 3 (also while refreshing)
      };
    }

    // Rows 5–6: cached data stays on every screen.
    if (last is Offline) return const SyncStatus(SyncScenario.offlineCached);
    if (last is Failed) return const SyncStatus(SyncScenario.errorRetry);
    if (last is NeedsPcUpdate) return const SyncStatus(SyncScenario.errorRetry, note: SyncNote.updatePcApp);

    final stuck = switch (last) {
      Loaded(:final uploadStuck) => uploadStuck,
      Incomplete(:final uploadStuck) => uploadStuck,
      _ => false,
    };
    final note = stuck ? SyncNote.uploadStuck : null;

    // Row 7 before 8–9: an expired plan also makes the PC look stale.
    if (plan == CloudPlanKind.expired || plan == CloudPlanKind.unpaid) {
      return SyncStatus(SyncScenario.synced, planAttention: true, note: note);
    }
    if (heartbeat?.pcCloudOn == false) return SyncStatus(SyncScenario.cloudTurnedOff, note: note);
    final seen = heartbeat?.pcSeenAt;
    if (seen != null && now.difference(seen) > staleAfter) {
      return SyncStatus(SyncScenario.staleOverOneDay, note: note);
    }
    return SyncStatus(SyncScenario.synced, note: note);
  }
}
// Authored by: Moazzam Samoo
