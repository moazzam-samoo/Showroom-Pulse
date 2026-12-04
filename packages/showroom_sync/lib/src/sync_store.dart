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
}
// Authored by: Moazzam Samoo
