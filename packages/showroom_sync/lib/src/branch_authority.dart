import 'dart:async';

import 'model.dart';
import 'sync_store.dart';

/// Runs the business rules for a command against the branch's own data and
/// says what to publish. In the app this is the `showroom_domain` handler
/// run inside an Isar transaction.
typedef CommandHandler = FutureOr<CommandOutcome> Function(SyncCommand command);

/// The branch PC's role: it decides every pending command of its branch
/// with [handler] and publishes the result.
///
/// A decision is remembered per command uid before it is published, so a
/// lost connection never makes the PC count a payment twice: the next round
/// publishes the same decision again. In the app this memory is the local
/// `Command` row (status applied/rejected) written with the change itself.
class BranchAuthority {
  BranchAuthority(this.store, {required this.workspace, required this.branchId, required this.handler});

  final SyncStore store;
  final String workspace;
  final String branchId;
  final CommandHandler handler;

  final _decided = <String, CommandOutcome>{};

  /// Decides and publishes pending commands, oldest first. Stops at the
  /// first network error; the rest are handled next time.
  Future<({int applied, int rejected, bool offline})> process() async {
    var applied = 0;
    var rejected = 0;
    try {
      for (final c in await store.pendingCommands(workspace, branchId)) {
        final outcome = _decided[c.uid] ??= await handler(c);
        if (outcome.isApplied) {
          await store.applyCommand(workspace, c.uid, outcome.records);
          applied++;
        } else {
          await store.rejectCommand(workspace, c.uid, outcome.reason!);
          rejected++;
        }
      }
    } on SyncNetworkException {
      return (applied: applied, rejected: rejected, offline: true);
    }
    return (applied: applied, rejected: rejected, offline: false);
  }
}
// Authored by: Moazzam Samoo
