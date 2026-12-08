import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:showroom_sync/showroom_sync.dart';

import 'payment_proof.dart';

/// What this PC tells the owner's phone on `workspaces/<ws>` besides the
/// sync heartbeat (plan Task 1b): Cloud turned off, and the payment state.
/// Never the TID, amount or picture. A failed write never fails the
/// payment or the turn off; the next check writes it again.
class WorkspaceStatus {
  WorkspaceStatus(this.writer);

  final WorkspaceStatusWriter writer;

  /// `<ws>|<state>` last written, so the same state is not written every check.
  static const writtenKey = 'cloud_proof_state_written';

  /// The phone's payment state for [proof].
  static String stateOf(ProofState? proof) => switch (proof?.status) {
        ProofStatus.sent => 'waiting',
        ProofStatus.rejected => 'rejected',
        _ => 'none',
      };

  /// Writes the payment state of [proof] when it differs from the last one
  /// written for [workspace].
  Future<void> proof(String workspace, ProofState? proof) async {
    final state = stateOf(proof);
    final prefs = await SharedPreferences.getInstance();
    final mark = '$workspace|$state';
    if (prefs.getString(writtenKey) == mark) return;
    try {
      await writer.writeStatus(workspace, proofState: state);
      await prefs.setString(writtenKey, mark);
    } on Object catch (e) {
      debugPrint('Payment state for the phone not written: $e');
    }
  }

  /// Turn off Cloud: `pcCloudOn: false` first, while the login can still
  /// write, then [signOut]. Not online on this PC: only [signOut].
  static Future<void> turnOff(WorkspaceStatus? status, String? workspace, Future<void> Function() signOut) async {
    if (status != null && workspace != null) {
      try {
        await status.writer.writeStatus(workspace, cloudOn: false);
      } on Object catch (e) {
        debugPrint('Cloud off not written for the phone: $e');
      }
    }
    await signOut();
  }

  /// Turn on Cloud: `pcCloudOn: true` right away so the phone leaves "Cloud off"
  /// on the next refresh even before a publish finishes (or while sync is paused).
  static Future<void> turnOn(WorkspaceStatus? status, String? workspace) async {
    if (status == null || workspace == null) return;
    try {
      await status.writer.writeStatus(workspace, cloudOn: true);
    } on Object catch (e) {
      debugPrint('Cloud on not written for the phone: $e');
    }
  }
}
// Authored by: Moazzam Samoo
