import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_account.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_status_service.dart';
import 'package:tahir_showroom/app/features/cloud/domain/payment_proof.dart';
import 'package:tahir_showroom/app/features/cloud/domain/workspace_status.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/controllers/pay_controller.dart';

import 'pay_controller_test.dart' show MemoryProofs, testOffer;
import 'status_writer_fake.dart';

/// Plan Task 1b: the phone shows "Payment being checked" from
/// `workspaces/<ws>.proofState`, written by the PC (never the TID, amount
/// or picture), also after sync stopped.
void main() {
  late FakeStatusWriter writer;
  late WorkspaceStatus status;
  late MemoryProofs proofs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(CloudAccount.workspaceKey, 'ws-1');
    await prefs.setString(CloudAccount.uploadApprovedKey, 'ws-1');
    writer = FakeStatusWriter();
    status = WorkspaceStatus(writer);
    proofs = MemoryProofs();
  });

  var sent = 0;
  PayController pay() => PayController(
        loadOffer: () async => testOffer(),
        store: proofs,
        workspace: () async => 'ws-1',
        isLifetime: () => false,
        pickImage: () async => [1, 2, 3, 4, 5],
        shrink: (b) async => Uint8List.fromList(b.sublist(0, 3)),
        onSent: () => sent++,
        workspaceStatus: status,
      );

  Future<void> sendProof(PayController c) async {
    await c.load();
    c.chooseMethod(PayMethod.bank);
    c.tid.value = 'TX-998877';
    await c.pickReceipt();
    await c.submit();
  }

  ProofState? proof;
  CloudStatusService service({Object? readFails}) => CloudStatusService(
        read: (_) async => {'trialEndsAt': '2026-11-01', 'deleteAt': '2026-11-06'},
        readProof: (_) async => readFails != null ? throw readFails : proof,
        workspaceStatus: status,
        every: null,
        clock: () => DateTime(2026, 12, 6, 12),
      );

  test('Pay writes proofState waiting at once, with no TID, amount or picture', () async {
    await sendProof(pay());
    expect(proofs.docs['ws-1']!['tid'], 'TX-998877');
    expect(writer.statuses, [('ws-1', null, 'waiting')]);
  });

  test('a rejected proof writes rejected; an accepted one writes none; the same state is not written again',
      () async {
    final s = service();
    proof = const ProofState(status: ProofStatus.rejected, reason: 'TID not found');
    await s.refresh();
    await s.refresh();
    expect(writer.statuses, [('ws-1', null, 'rejected')]);

    proof = const ProofState(status: ProofStatus.paid);
    await s.refresh();
    expect(writer.statuses.last, ('ws-1', null, 'none'));

    proof = null; // the proof was removed after the check
    await s.refresh();
    expect(writer.statuses.length, 2);
  });

  test('after Pay wrote waiting, the status check does not write it again', () async {
    await sendProof(pay());
    proof = const ProofState(status: ProofStatus.sent);
    await service().refresh();
    expect(writer.statuses, [('ws-1', null, 'waiting')]);
  });

  test('a proof that cannot be read writes nothing', () async {
    await service(readFails: const SocketException('down')).refresh();
    expect(writer.statuses, isEmpty);
  });

  test('the status write works when sync has stopped', () async {
    writer.refuseHeartbeat = true; // the rules refuse the heartbeat after syncUntil
    proof = const ProofState(status: ProofStatus.rejected);
    await service().refresh();
    expect(writer.statuses, [('ws-1', null, 'rejected')]);
  });

  test('a failed status write does not fail the payment, and the next check writes it', () async {
    writer.failStatus = const SocketException('down');
    final c = pay();
    sent = 0;
    await sendProof(c);
    expect((c.error.value, sent, proofs.docs['ws-1']!['status']), ('', 1, 'sent'));
    expect(c.waiting, isTrue);

    writer.failStatus = null;
    proof = const ProofState(status: ProofStatus.sent);
    await service().refresh();
    expect(writer.statuses, [('ws-1', null, 'waiting')]);
  });
}
// Authored by: Moazzam Samoo
