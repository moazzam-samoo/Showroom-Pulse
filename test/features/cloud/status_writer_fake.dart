import 'package:showroom_sync/showroom_sync.dart';

/// Records what the PC writes on `workspaces/<ws>` for the phone. Like the
/// rules after sync stopped, it can refuse the heartbeat but take the status.
class FakeStatusWriter implements WorkspaceStatusWriter {
  final statuses = <(String, bool?, String?)>[];
  final beats = <(String, int?)>[];
  bool refuseHeartbeat = false;
  Object? failStatus;
  void Function()? onStatus;

  @override
  Future<void> writeHeartbeat(String workspace, {required int? publishedSeq}) async {
    if (refuseHeartbeat) throw StateError('403: sync stopped');
    beats.add((workspace, publishedSeq));
  }

  @override
  Future<void> writeStatus(String workspace, {bool? cloudOn, String? proofState}) async {
    onStatus?.call();
    if (failStatus != null) throw failStatus!;
    statuses.add((workspace, cloudOn, proofState));
  }
}
// Authored by: Moazzam Samoo
