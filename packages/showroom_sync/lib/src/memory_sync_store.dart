import 'model.dart';
import 'sync_store.dart';

class _Workspace {
  final commands = <String, SyncCommand>{}; // insertion order = creation order
  final records = <String, SyncRecord>{};
  var changeSeq = 0;
  var version = 0; // bumped on every committed write, for optimistic retries
}

/// [SyncStore] in memory, with the same rules as the Firestore layout.
/// Tests can make calls fail ([failNext], [failAfterCalls]) or lose the
/// reply after a write took effect ([loseNextReply]). [applyCommand] runs
/// like a Firestore transaction: it reads, yields, and retries if another
/// write committed in between.
class MemorySyncStore implements SyncStore {
  final _spaces = <String, _Workspace>{};

  /// The next N calls fail before doing anything.
  int failNext = 0;

  /// The next N writes take effect, then fail as if the reply was lost.
  int loseNextReply = 0;

  int? _callsLeft;

  /// Number of transactions that had to retry because of a concurrent write.
  int conflictRetries = 0;

  /// The next [calls] calls succeed and the one after them fails once (a
  /// connection cut in the middle of a sync); later calls work again.
  void failAfterCalls(int calls) => _callsLeft = calls;

  _Workspace _ws(String id) => _spaces.putIfAbsent(id, _Workspace.new);

  void _enter() {
    if (_callsLeft != null) {
      if (_callsLeft == 0) {
        _callsLeft = null;
        throw const SyncNetworkException();
      }
      _callsLeft = _callsLeft! - 1;
    }
    if (failNext > 0) {
      failNext--;
      throw const SyncNetworkException();
    }
  }

  void _reply() {
    if (loseNextReply > 0) {
      loseNextReply--;
      throw const SyncNetworkException('Reply lost');
    }
  }

  @override
  Future<bool> createCommand(String workspace, SyncCommand command) async {
    _enter();
    final ws = _ws(workspace);
    if (ws.commands.containsKey(command.uid)) {
      _reply();
      return false;
    }
    ws.commands[command.uid] = command.copyWith(status: CommandStatus.pending);
    ws.version++;
    _reply();
    return true;
  }

  @override
  Future<SyncCommand?> command(String workspace, String uid) async {
    _enter();
    return _ws(workspace).commands[uid];
  }

  @override
  Future<List<SyncCommand>> pendingCommands(String workspace, String branchId) async {
    _enter();
    return _ws(workspace)
        .commands
        .values
        .where((c) => c.status == CommandStatus.pending && c.branchId == branchId)
        .toList();
  }

  @override
  Future<int> applyCommand(String workspace, String uid, List<SyncRecord> records) async {
    _enter();
    final ws = _ws(workspace);
    while (true) {
      final version = ws.version;
      final cmd = ws.commands[uid];
      if (cmd == null) throw StateError('No command $uid');
      if (cmd.status == CommandStatus.applied) return cmd.appliedSeq!;
      if (cmd.status == CommandStatus.rejected) throw StateError('Command $uid was rejected');
      var seq = ws.changeSeq;

      await Future<void>.delayed(Duration.zero); // other transactions may commit here
      if (ws.version != version) {
        conflictRetries++;
        continue;
      }

      for (final r in records) {
        seq++;
        ws.records[r.key] = r.withSeq(seq);
      }
      ws.changeSeq = seq;
      ws.commands[uid] = cmd.copyWith(status: CommandStatus.applied, appliedSeq: seq);
      ws.version++;
      _reply();
      return seq;
    }
  }

  @override
  Future<void> rejectCommand(String workspace, String uid, String reason) async {
    _enter();
    final ws = _ws(workspace);
    final cmd = ws.commands[uid];
    if (cmd == null) throw StateError('No command $uid');
    if (cmd.status == CommandStatus.pending) {
      ws.commands[uid] = cmd.copyWith(status: CommandStatus.rejected, reason: reason);
      ws.version++;
    }
    _reply();
  }

  @override
  Future<List<SyncRecord>> changesAfter(String workspace, int seq,
      {int limit = 500, Set<String>? branches}) async {
    _enter();
    final list = _ws(workspace)
        .records
        .values
        .where((r) => r.seq > seq && (branches == null || branches.contains(r.branchId)))
        .toList()
      ..sort((a, b) => a.seq.compareTo(b.seq));
    return list.take(limit).map((r) => r.withSeq(r.seq)).toList();
  }

  @override
  Future<int> changeSeq(String workspace) async {
    _enter();
    return _ws(workspace).changeSeq;
  }

  @override
  Future<int> publish(String workspace, List<SyncRecord> records, {required int afterSeq}) async {
    _enter();
    final ws = _ws(workspace);
    if (ws.changeSeq != afterSeq) throw SeqConflictException(ws.changeSeq);
    if (records.isEmpty) return afterSeq;
    var seq = afterSeq;
    for (final r in records) {
      seq++;
      ws.records[r.key] = r.withSeq(seq);
    }
    ws.changeSeq = seq;
    ws.version++;
    _reply();
    return seq;
  }
}
// Authored by: Moazzam Samoo
