import 'model.dart';

/// The shared side of sync: Firestore in the app, memory in tests. Layout
/// and rules: docs/plans/spike-s3-sync.md. Every method may throw
/// [SyncNetworkException]; a failed call may or may not have taken effect
/// (lost reply), so every write is safe to repeat.
abstract interface class SyncStore {
  /// Stores [command] if no command with its uid exists yet. Returns false
  /// when it was already there (a retry), which callers treat as success.
  Future<bool> createCommand(String workspace, SyncCommand command);

  Future<SyncCommand?> command(String workspace, String uid);

  /// Pending commands of [branchId], oldest first.
  Future<List<SyncCommand>> pendingCommands(String workspace, String branchId);

  /// In one transaction: gives each record the next workspace `changeSeq`,
  /// writes the records and marks the command applied. Applying an applied
  /// command again changes nothing. Returns the command's `appliedSeq`.
  Future<int> applyCommand(String workspace, String uid, List<SyncRecord> records);

  /// Marks a pending command rejected with a reason code.
  Future<void> rejectCommand(String workspace, String uid, String reason);

  /// Records changed after [seq], in seq order, at most [limit]. With
  /// [branches], only records of those branches.
  Future<List<SyncRecord>> changesAfter(String workspace, int seq,
      {int limit = 500, Set<String>? branches});

  /// The workspace `changeSeq` (0 for a new workspace).
  Future<int> changeSeq(String workspace);

  /// R1: the branch PC is the only writer and publishes its records
  /// directly. In one transaction: checks the workspace `changeSeq` is
  /// still [afterSeq] (else [SeqConflictException], nothing written), gives
  /// the records `afterSeq + 1 ...`, writes them and the new `changeSeq`.
  /// Returns the new `changeSeq`. A lost reply shows up on the retry as a
  /// conflict, and the caller re-checks what the cloud holds.
  Future<int> publish(String workspace, List<SyncRecord> records, {required int afterSeq});
}

/// R1: what the branch PC tells the owner's phone on `workspaces/<ws>`,
/// next to `changeSeq` (plan Task 1b). Never the records themselves.
abstract interface class WorkspaceStatusWriter {
  /// The payment states the phone shows.
  static const proofStates = {'none', 'waiting', 'rejected'};

  /// After a publish run that ended synced: `pcSeenAt` (server time),
  /// `pcCloudOn: true` and, when given, `publishedSeq` (the `changeSeq` of a
  /// complete round). Needs sync to be allowed.
  Future<void> writeHeartbeat(String workspace, {required int? publishedSeq});

  /// `pcCloudOn` (false when Cloud is turned off) and/or `proofState` (with
  /// `proofAt` as server time). Allowed also after sync stopped.
  Future<void> writeStatus(String workspace, {bool? cloudOn, String? proofState});
}
// Authored by: Moazzam Samoo
