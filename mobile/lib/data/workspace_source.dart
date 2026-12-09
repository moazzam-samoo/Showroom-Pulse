import 'app_clock.dart';
import 'fixtures/fixture_ledger_builder.dart';

/// The PC's heartbeat on `workspaces/<ws>` (Task 1b): when it was last seen,
/// whether its Cloud is on, the last complete publish and the payment proof.
class Heartbeat {
  const Heartbeat({
    this.pcSeenAt,
    this.pcCloudOn,
    this.publishedSeq,
    this.changeSeq,
    this.proofState,
    this.proofAt,
  });

  /// Pakistan wall time (§B: the time on every chip and PDF).
  final DateTime? pcSeenAt;
  final bool? pcCloudOn;

  /// `lastSeq` of the PC's last **complete** publish round.
  final int? publishedSeq;
  final int? changeSeq;
  final String? proofState;
  final DateTime? proofAt;

  static Heartbeat fromDoc(Map<String, Object?> d) => Heartbeat(
        pcSeenAt: BusinessTime.parse(d['pcSeenAt']),
        pcCloudOn: d['pcCloudOn'] is bool ? d['pcCloudOn'] as bool : null,
        publishedSeq: d['publishedSeq'] is int ? d['publishedSeq'] as int : null,
        changeSeq: d['changeSeq'] is int ? d['changeSeq'] as int : null,
        proofState: d['proofState'] is String ? d['proofState'] as String : null,
        proofAt: BusinessTime.parse(d['proofAt']),
      );

  Map<String, Object?> toJson() => {
        'pcSeenAt': pcSeenAt?.toIso8601String(),
        'pcCloudOn': pcCloudOn,
        'publishedSeq': publishedSeq,
        'changeSeq': changeSeq,
        'proofState': proofState,
        'proofAt': proofAt?.toIso8601String(),
      };

  static Heartbeat fromJson(Map<String, Object?> j) => Heartbeat(
        pcSeenAt: BusinessTime.parse(j['pcSeenAt']),
        pcCloudOn: j['pcCloudOn'] as bool?,
        publishedSeq: j['publishedSeq'] as int?,
        changeSeq: j['changeSeq'] as int?,
        proofState: j['proofState'] as String?,
        proofAt: BusinessTime.parse(j['proofAt']),
      );
}

/// What one refresh found (plan §A). `cached` is the last complete copy the
/// phone holds, or null when it has none yet.
sealed class WorkspaceLoad {
  const WorkspaceLoad();
}

/// A complete copy is on the phone (new, or the same as before).
final class Loaded extends WorkspaceLoad {
  const Loaded(this.dataset, this.heartbeat, this.subscription, {this.uploadStuck = false});
  final WorkspaceDataset dataset;
  final Heartbeat heartbeat;

  /// `subscriptions/<ws>` as read (null when there is none).
  final Map<String, Object?>? subscription;

  /// The PC's last upload has not finished for more than 15 minutes.
  final bool uploadStuck;
}

/// The PC was publishing while the phone pulled; nothing was applied.
final class Incomplete extends WorkspaceLoad {
  const Incomplete(this.cached, {this.uploadStuck = false});
  final WorkspaceDataset? cached;
  final bool uploadStuck;
}

/// The PC app is too old to mark complete copies (§A).
final class NeedsPcUpdate extends WorkspaceLoad {
  const NeedsPcUpdate(this.cached);
  final WorkspaceDataset? cached;
}

/// An updated PC that has not finished its first complete upload yet.
final class WaitingFirstUpload extends WorkspaceLoad {
  const WaitingFirstUpload(this.cached);
  final WorkspaceDataset? cached;
}

/// No network (or the server could not be reached).
final class Offline extends WorkspaceLoad {
  const Offline(this.cached);
  final WorkspaceDataset? cached;
}

/// Any other failure (busy server, bad data, refused token).
final class Failed extends WorkspaceLoad {
  const Failed(this.message, this.cached);
  final String message;
  final WorkspaceDataset? cached;
}

/// The PC revoked this phone.
final class Revoked extends WorkspaceLoad {
  const Revoked();
}

/// The online copy was deleted.
final class Deleted extends WorkspaceLoad {
  const Deleted();
}

/// The session ended while this refresh ran; its result was thrown away.
final class Discarded extends WorkspaceLoad {
  const Discarded();
}

/// Where the owner session's data comes from.
abstract interface class WorkspaceSource {
  /// The last complete copy on the phone; null when nothing is cached yet.
  Future<WorkspaceDataset?> cached();

  /// One refresh in the §A order.
  Future<WorkspaceLoad> refresh();

  /// The auto refresh's cheap check (one read): is there something a
  /// [refresh] would change? Offline is false; anything else odd is true,
  /// so the refresh tells why.
  Future<bool> hasNews();
}

/// The sample data (Demo, tests, previews).
class FixtureWorkspaceSource implements WorkspaceSource {
  FixtureWorkspaceSource(this.dataset, {this.heartbeat = const Heartbeat()});
  final WorkspaceDataset dataset;
  final Heartbeat heartbeat;

  @override
  Future<WorkspaceDataset?> cached() async => dataset;

  @override
  Future<WorkspaceLoad> refresh() async => Loaded(dataset, heartbeat, null);

  @override
  Future<bool> hasNews() async => false;
}
// Authored by: Moazzam Samoo
