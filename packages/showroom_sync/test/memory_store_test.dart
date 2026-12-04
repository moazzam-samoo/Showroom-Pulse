import 'package:showroom_sync/showroom_sync.dart';
import 'package:test/test.dart';

import 'helpers.dart';

/// The in-memory store behaves like the Firestore layout in
/// docs/plans/spike-s3-sync.md, so the client and authority can be tested
/// without the network.
void main() {
  late MemorySyncStore store;
  setUp(() => store = MemorySyncStore());

  SyncRecord rec(String type, String uid, {String branch = 'SDR'}) =>
      SyncRecord(type: type, uid: uid, branchId: branch, data: {'x': uid});

  test('a command is created once; the second create reports it exists', () async {
    final c = payment('C1', 500000, uid: 'cmd-x');
    expect(await store.createCommand(workspace, c), isTrue);
    expect(await store.createCommand(workspace, c), isFalse);
    expect((await store.pendingCommands(workspace, 'SDR')).map((c) => c.uid), ['cmd-x']);
  });

  test('applying stamps each record with the next changeSeq', () async {
    await store.createCommand(workspace, payment('C1', 1, uid: 'a'));
    await store.createCommand(workspace, payment('C1', 1, uid: 'b'));
    expect(await store.applyCommand(workspace, 'a', [rec('payment', 'a'), rec('contract', 'C1')]), 2);
    expect(await store.applyCommand(workspace, 'b', [rec('payment', 'b')]), 3);

    final changes = await store.changesAfter(workspace, 0);
    expect(changes.map((r) => (r.key, r.seq)),
        [('payment_a', 1), ('contract_C1', 2), ('payment_b', 3)]);
    final a = (await store.command(workspace, 'a'))!;
    expect((a.status, a.appliedSeq), (CommandStatus.applied, 2));
    expect(await store.pendingCommands(workspace, 'SDR'), isEmpty);
  });

  test('applying the same command again changes nothing', () async {
    await store.createCommand(workspace, payment('C1', 1, uid: 'a'));
    expect(await store.applyCommand(workspace, 'a', [rec('payment', 'a')]), 1);
    expect(await store.applyCommand(workspace, 'a', [rec('payment', 'a')]), 1);
    expect((await store.changesAfter(workspace, 0)).length, 1);
  });

  test('a record changed again keeps one document with the newer seq', () async {
    await store.createCommand(workspace, payment('C1', 1, uid: 'a'));
    await store.createCommand(workspace, payment('C1', 1, uid: 'b'));
    await store.applyCommand(workspace, 'a', [rec('contract', 'C1')]);
    await store.applyCommand(workspace, 'b', [rec('contract', 'C1')]);
    final changes = await store.changesAfter(workspace, 0);
    expect(changes.map((r) => (r.key, r.seq)), [('contract_C1', 2)]);
  });

  test('a rejected command keeps its reason and publishes nothing', () async {
    await store.createCommand(workspace, payment('C1', 1, uid: 'a'));
    await store.rejectCommand(workspace, 'a', 'overpayment');
    final a = (await store.command(workspace, 'a'))!;
    expect((a.status, a.reason), (CommandStatus.rejected, 'overpayment'));
    expect(await store.changesAfter(workspace, 0), isEmpty);
  });

  test('changes come after a seq, in pages, and only for the asked branches', () async {
    for (var i = 1; i <= 5; i++) {
      final branch = i.isEven ? 'HYD' : 'SDR';
      await store.createCommand(workspace, payment('C$i', 1, uid: 'c$i', branch: branch));
      await store.applyCommand(workspace, 'c$i', [rec('payment', 'c$i', branch: branch)]);
    }
    expect((await store.changesAfter(workspace, 2, limit: 2)).map((r) => r.seq), [3, 4]);
    expect((await store.changesAfter(workspace, 0, branches: {'HYD'})).map((r) => r.uid),
        ['c2', 'c4']);
  });

  test('commands of other workspaces are separate', () async {
    await store.createCommand('ws-2', payment('C1', 1, uid: 'a'));
    expect(await store.createCommand(workspace, payment('C1', 1, uid: 'a')), isTrue);
  });

  test('a network failure before the call changes nothing', () async {
    store.failNext = 1;
    await expectLater(store.createCommand(workspace, payment('C1', 1, uid: 'a')),
        throwsA(isA<SyncNetworkException>()));
    expect(await store.command(workspace, 'a'), isNull);
  });

  test('a lost reply: the change is stored, then the call fails', () async {
    store.loseNextReply = 1;
    await expectLater(store.createCommand(workspace, payment('C1', 1, uid: 'a')),
        throwsA(isA<SyncNetworkException>()));
    expect(await store.command(workspace, 'a'), isNotNull);
  });

  test('concurrent applies never share a seq', () async {
    for (var i = 0; i < 20; i++) {
      await store.createCommand(workspace, payment('C$i', 1, uid: 'c$i'));
    }
    await Future.wait([
      for (var i = 0; i < 20; i++)
        store.applyCommand(workspace, 'c$i', [rec('payment', 'c$i'), rec('contract', 'C$i')]),
    ]);
    final seqs = (await store.changesAfter(workspace, 0)).map((r) => r.seq).toList();
    expect(seqs, List.generate(40, (i) => i + 1));
    expect(store.conflictRetries, greaterThan(0),
        reason: 'the test really overlapped transactions');
  });
}
// Authored by: Moazzam Samoo
