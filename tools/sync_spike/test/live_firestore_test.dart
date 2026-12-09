@Tags(['live'])
library;

import 'dart:io';

import 'package:showroom_sync/showroom_sync.dart';
import 'package:sync_spike/firestore_sync_store.dart';
import 'package:sync_spike/live.dart';
import 'package:test/test.dart';

/// The same rules as the in-memory store, on the real Firestore project,
/// in a scratch area (`sync_spike/<run>`) that is deleted afterwards.
/// Runs only with SYNC_SPIKE_LIVE=1 and the service account in
/// %USERPROFILE%\.showroom_pulse\firebase-admin.json, or on the emulator
/// with FIRESTORE_EMULATOR_HOST as well (see firebase/rules_test/README.md).
void main() {
  final enabled = Platform.environment['SYNC_SPIKE_LIVE'] == '1';
  late LiveRun run;
  late FirestoreSyncStore store;
  const ws = 'ws-live';

  SyncCommand cmd(String uid, {String contract = 'C1', int amount = 100000, String branch = 'SDR'}) =>
      SyncCommand(
        uid: uid,
        type: 'RecordPayment',
        schemaVersion: 1,
        branchId: branch,
        deviceId: 'PC-A',
        payload: {'contract': contract, 'amountPaisa': amount},
        clientTime: DateTime.now().toUtc(),
      );

  SyncRecord rec(String type, String uid) =>
      SyncRecord(type: type, uid: uid, branchId: 'SDR', data: {'amountPaisa': 100000});

  setUpAll(() async {
    if (!enabled) return;
    run = await LiveRun.start();
    store = run.store;
  });
  tearDownAll(() async {
    if (enabled) await run.cleanUp();
  });

  test('create is idempotent', () async {
    expect(await store.createCommand(ws, cmd('a')), isTrue);
    expect(await store.createCommand(ws, cmd('a')), isFalse);
    expect((await store.pendingCommands(ws, 'SDR')).map((c) => c.uid), ['a']);
  }, skip: !enabled);

  test('apply stamps seqs, marks applied, and is idempotent', () async {
    await store.createCommand(ws, cmd('b'));
    final first = await store.applyCommand(ws, 'a', [rec('payment', 'a'), rec('contract', 'C1')]);
    expect(first, 2);
    expect(await store.applyCommand(ws, 'a', [rec('payment', 'a')]), 2);
    expect(await store.applyCommand(ws, 'b', [rec('payment', 'b')]), 3);
    expect((await store.command(ws, 'a'))!.status, CommandStatus.applied);
    expect((await store.changesAfter(ws, 0)).map((r) => (r.key, r.seq)),
        [('payment_a', 1), ('contract_C1', 2), ('payment_b', 3)]);
    expect((await store.changesAfter(ws, 1, limit: 1)).map((r) => r.seq), [2]);
  }, skip: !enabled);

  test('reject keeps the reason', () async {
    await store.createCommand(ws, cmd('r', amount: 999999999));
    await store.rejectCommand(ws, 'r', 'overpayment');
    final r = (await store.command(ws, 'r'))!;
    expect((r.status, r.reason), (CommandStatus.rejected, 'overpayment'));
  }, skip: !enabled);

  test('concurrent applies never share a seq', () async {
    const n = 8;
    for (var i = 0; i < n; i++) {
      await store.createCommand('ws-conc', cmd('k$i'));
    }
    await Future.wait([
      for (var i = 0; i < n; i++) store.applyCommand('ws-conc', 'k$i', [rec('payment', 'k$i')]),
    ]);
    final seqs = (await store.changesAfter('ws-conc', 0)).map((r) => r.seq).toList();
    expect(seqs, List.generate(n, (i) => i + 1));
    print('conflict retries: ${store.conflictRetries}');
  }, skip: !enabled, timeout: const Timeout(Duration(minutes: 2)));

  test('R1 publish: seqs after the last one, stale changeSeq refused', () async {
    const w = 'ws-publish';
    expect(await store.changeSeq(w), 0);
    expect(await store.publish(w, [rec('bike', 'p1'), rec('bike', 'p2')], afterSeq: 0), 2);
    await expectLater(store.publish(w, [rec('bike', 'p3')], afterSeq: 0),
        throwsA(isA<SeqConflictException>().having((e) => e.actual, 'actual', 2)));
    expect(await store.publish(w, [rec('bike', 'p1')], afterSeq: 2), 3);
    expect((await store.changesAfter(w, 0)).map((r) => (r.key, r.seq)), [('bike_p2', 2), ('bike_p1', 3)]);
    expect(await store.changeSeq(w), 3);
  }, skip: !enabled);

  test('R1 heartbeat and status: only on an existing workspace, next to changeSeq', () async {
    const w = 'ws-beat';
    await expectLater(store.writeHeartbeat(w, publishedSeq: 0), throwsA(isA<FirestoreException>()),
        reason: 'the heartbeat never creates the workspace');
    expect(await store.publish(w, [rec('bike', 'h1')], afterSeq: 0), 1);
    await store.writeHeartbeat(w, publishedSeq: 1);
    var f = await run.workspaceFields(w);
    expect((f['changeSeq'], f['publishedSeq'], f['pcCloudOn']), (1, 1, true));
    expect(f['pcSeenAt'], isA<DateTime>());

    await store.writeStatus(w, proofState: 'waiting');
    await store.writeStatus(w, cloudOn: false);
    f = await run.workspaceFields(w);
    expect((f['changeSeq'], f['publishedSeq'], f['pcCloudOn'], f['proofState']), (1, 1, false, 'waiting'));
    expect(f['proofAt'], isA<DateTime>());
    expect(await store.publish(w, [rec('bike', 'h2')], afterSeq: 1), 2, reason: 'publish keeps working after it');
  }, skip: !enabled);

  test('two devices: a payment from PC-A reaches PC-B once', () async {
    const w = 'ws-flow';
    final outbox = MemoryOutbox();
    final pcA = SyncClient(store, workspace: w, outbox: outbox, cursor: MemoryCursor());
    final pcB = SyncClient(store, workspace: w, outbox: MemoryOutbox(), cursor: MemoryCursor());
    final remaining = {'C1': 1000000};
    final authority = BranchAuthority(store, workspace: w, branchId: 'SDR', handler: (c) {
      final amount = c.payload['amountPaisa'] as int;
      remaining['C1'] = remaining['C1']! - amount;
      return CommandOutcome.applied([
        SyncRecord(type: 'payment', uid: c.uid, branchId: 'SDR', data: {'amountPaisa': amount}),
        SyncRecord(type: 'contract', uid: 'C1', branchId: 'SDR', data: {'remainingPaisa': remaining['C1']}),
      ]);
    });

    await outbox.add(cmd('f1', amount: 250000));
    expect((await pcA.push()).sent, 1);
    expect((await pcA.push()).sent, 0);
    expect((await authority.process()).applied, 1);

    final got = <SyncRecord>[];
    expect(await pcB.pull(got.addAll), 2);
    expect(got.firstWhere((r) => r.type == 'contract').data['remainingPaisa'], 750000);
    expect(await pcB.pull(got.addAll), 0);
  }, skip: !enabled);
}
// Authored by: Moazzam Samoo
