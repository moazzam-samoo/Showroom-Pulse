/// Where a command stands on the server side.
enum CommandStatus { pending, applied, rejected }

/// One user action sent to other devices, e.g. `RecordPayment`. [uid] is
/// made on the device and is the idempotency key: the same command sent
/// twice is stored once.
class SyncCommand {
  const SyncCommand({
    required this.uid,
    required this.type,
    required this.schemaVersion,
    required this.branchId,
    required this.deviceId,
    required this.payload,
    required this.clientTime,
    this.status = CommandStatus.pending,
    this.reason,
    this.appliedSeq,
  });

  final String uid;
  final String type;
  final int schemaVersion;
  final String branchId;
  final String deviceId;

  /// Command data. Money is integer paisa.
  final Map<String, Object?> payload;
  final DateTime clientTime;

  final CommandStatus status;

  /// Reason code when [status] is rejected, e.g. `overpayment`.
  final String? reason;

  /// The workspace `changeSeq` after the command was applied.
  final int? appliedSeq;

  SyncCommand copyWith({CommandStatus? status, String? reason, int? appliedSeq}) => SyncCommand(
        uid: uid,
        type: type,
        schemaVersion: schemaVersion,
        branchId: branchId,
        deviceId: deviceId,
        payload: payload,
        clientTime: clientTime,
        status: status ?? this.status,
        reason: reason ?? this.reason,
        appliedSeq: appliedSeq ?? this.appliedSeq,
      );
}

/// One synced record (bike, contract, payment, ...) as published by the
/// branch authority. [seq] is the workspace `changeSeq` of its last change.
class SyncRecord {
  const SyncRecord({
    required this.type,
    required this.uid,
    required this.branchId,
    required this.data,
    this.seq = 0,
    this.deleted = false,
  });

  final String type;
  final String uid;
  final String branchId;
  final Map<String, Object?> data;
  final int seq;

  /// Tombstone: the record was deleted. Documents are never removed, so
  /// other devices learn about the delete.
  final bool deleted;

  /// Document id in `records/`.
  String get key => '${type}_$uid';

  SyncRecord withSeq(int seq) => SyncRecord(
      type: type, uid: uid, branchId: branchId, data: Map.of(data), seq: seq, deleted: deleted);
}

/// What the branch authority decided for a command.
class CommandOutcome {
  const CommandOutcome.applied(this.records) : reason = null;
  const CommandOutcome.rejected(String this.reason) : records = const [];

  /// Records to publish when applied.
  final List<SyncRecord> records;

  /// Reason code when rejected.
  final String? reason;

  bool get isApplied => reason == null;
}

/// The network or Firestore could not be reached. Nothing is lost: the
/// caller retries later.
class SyncNetworkException implements Exception {
  const SyncNetworkException([this.message = 'Network unavailable']) : status = null;

  /// The server answered but was busy or failing (429, 5xx).
  const SyncNetworkException.http(this.message, int this.status);

  final String message;

  /// The HTTP status when the server answered but was busy (429, 5xx); null
  /// when it could not be reached at all (no connection, timeout).
  final int? status;
  @override
  String toString() => 'SyncNetworkException: $message';
}
/// The workspace changed since the writer last looked: someone else
/// published, or the writer's own earlier publish went through without a
/// reply. [actual] is the workspace `changeSeq` now.
class SeqConflictException implements Exception {
  const SeqConflictException(this.actual);
  final int actual;
  @override
  String toString() => 'SeqConflictException: workspace is at $actual';
}
// Authored by: Moazzam Samoo
