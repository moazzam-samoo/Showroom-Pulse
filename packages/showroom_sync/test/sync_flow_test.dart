import 'package:showroom_sync/showroom_sync.dart';
import 'package:test/test.dart';

import 'helpers.dart';

/// Push (outbox → store), the branch authority, and pull, with two devices.
void main() {
  late MemorySyncStore store;
  late MemoryOutbox outboxA;
  late SyncClient pcA;
  late SyncClient pcB;
  late ContractBook book;
  late BranchAuthority authority;
  late Replica replicaB;

  setUp(() {
    store = MemorySyncStore();
    outboxA = MemoryOutbox();
    pcA = SyncClient(store, workspace: workspace, outbox: outboxA, cursor: MemoryCursor());
    pcB = SyncClient(store, workspace: workspace, outbox: MemoryOutbox(), cursor: MemoryCursor());
    book = ContractBook({'C1': 1000000, 'C2': 300000});
    authority = BranchAuthority(store, workspace: workspace, branchId: 'SDR', handler: book.handle);
    replicaB = Replica();
  });

  group('push', () {
    test('pending commands go out in order and are marked sent', () async {
      await outboxA.add(payment('C1', 100000, uid: 'p1'));
      await outboxA.add(payment('C1', 200000, uid: 'p2'));
      final r = await pcA.push();
      expect((r.sent, r.offline), (2, false));
      expect(await outboxA.pending(), isEmpty);
      expect((await store.pendingCommands(workspace, 'SDR')).map((c) => c.uid), ['p1', 'p2']);
    });

    test('offline: push stops at the first failure and keeps the order', () async {
      await outboxA.add(payment('C1', 100000, uid: 'p1'));
      await outboxA.add(payment('C1', 200000, uid: 'p2'));
      store.failNext = 1;
      final r = await pcA.push();
      expect((r.sent, r.offline), (0, true));
      expect((await outboxA.pending()).map((c) => c.uid), ['p1', 'p2']);

      final later = await pcA.push();
      expect(later.sent, 2);
      expect((await store.pendingCommands(workspace, 'SDR')).map((c) => c.uid), ['p1', 'p2']);
    });

    test('lost reply: the retry finds the command already there and marks it sent',
        () async {
      await outboxA.add(payment('C1', 100000, uid: 'p1'));
      store.loseNextReply = 1;
      expect((await pcA.push()).offline, isTrue);
      expect((await outboxA.pending()).map((c) => c.uid), ['p1'], reason: 'still pending locally');

      expect((await pcA.push()).sent, 1);
      expect(await outboxA.pending(), isEmpty);
      expect((await store.pendingCommands(workspace, 'SDR')).length, 1);
    });
  });

  group('branch authority', () {
    test('applies its pending commands and publishes the records', () async {
      await store.createCommand(workspace, payment('C1', 400000, uid: 'p1'));
      final r = await authority.process();
      expect((r.applied, r.rejected), (1, 0));
      expect((await store.command(workspace, 'p1'))!.status, CommandStatus.applied);
      final changes = await store.changesAfter(workspace, 0);
      expect(changes.map((c) => c.key), ['payment_p1', 'contract_C1']);
      expect(changes.last.data['remainingPaisa'], 600000);
    });

    test('a command the rules refuse is rejected with the reason', () async {
      await store.createCommand(workspace, payment('C2', 999999999, uid: 'big'));
      final r = await authority.process();
      expect((r.applied, r.rejected), (0, 1));
      final c = (await store.command(workspace, 'big'))!;
      expect((c.status, c.reason), (CommandStatus.rejected, 'overpayment'));
      expect(book.remaining['C2'], 300000);
      expect(await store.changesAfter(workspace, 0), isEmpty);
    });

    test('commands of another branch are left alone', () async {
      await store.createCommand(workspace, payment('C1', 1, uid: 'h1', branch: 'HYD'));
      expect((await authority.process()).applied, 0);
      expect((await store.command(workspace, 'h1'))!.status, CommandStatus.pending);
    });

    test('commands are applied in the order they were made', () async {
      await store.createCommand(workspace, payment('C2', 200000, uid: 'p1'));
      await store.createCommand(workspace, payment('C2', 200000, uid: 'p2'));
      await authority.process();
      expect((await store.command(workspace, 'p1'))!.status, CommandStatus.applied);
      expect((await store.command(workspace, 'p2'))!.reason, 'overpayment',
          reason: 'only 1,000 Rs was left after the first');
    });

    test('a lost reply while applying does not apply the payment twice', () async {
      await store.createCommand(workspace, payment('C1', 100000, uid: 'p1'));
      store.loseNextReply = 1;
      await authority.process();
      // The authority does not know whether it worked; next round it must
      // not apply again (its local book already counted it once).
      await authority.process();
      expect(book.remaining['C1'], 900000);
      expect((await store.changesAfter(workspace, 0)).where((r) => r.type == 'payment').length, 1);
    });
  });

  group('authority failures', () {
    test('a failure before the apply reaches the store: the next round publishes '
        'the same result without counting the payment again', () async {
      await store.createCommand(workspace, payment('C1', 100000, uid: 'p1'));
      store.failNext = 2; // pendingCommands succeeds below only after this
      expect((await authority.process()).offline, isTrue);
      store.failNext = 0;
      await store.createCommand(workspace, payment('C1', 50000, uid: 'p2'));
      store.failAfterCalls(1); // pendingCommands works, applyCommand fails
      expect((await authority.process()).offline, isTrue);
      expect(book.remaining['C1'], 900000, reason: 'counted once locally');

      final r = await authority.process();
      expect((r.applied, r.offline), (2, false));
      expect(book.remaining['C1'], 850000, reason: 'p1 not counted twice');
      final pay = (await store.changesAfter(workspace, 0)).where((r) => r.type == 'payment');
      expect(pay.map((r) => r.uid), ['p1', 'p2']);
    });
  });

  group('two devices', () {
    test('a payment made on PC-A reaches PC-B exactly once', () async {
      await outboxA.add(payment('C1', 250000, uid: 'p1'));
      await pcA.push();
      await authority.process();

      expect(await pcB.pull(replicaB.apply), 2);
      expect(replicaB.ofType('payment').single.data['amountPaisa'], 250000);
      expect(replicaB.records['contract_C1']!.data['remainingPaisa'], 750000);

      expect(await pcB.pull(replicaB.apply), 0, reason: 'nothing new');
      expect(replicaB.ofType('payment').length, 1);
    });

    test('pull goes page by page and remembers where it stopped', () async {
      for (var i = 1; i <= 5; i++) {
        await outboxA.add(payment('C1', 1000, uid: 'p$i'));
      }
      await pcA.push();
      await authority.process();
      // 5 payment records + 1 contract record (one document, changed 5 times).
      expect(await pcB.pull(replicaB.apply, pageSize: 3), 6);
      expect(replicaB.applyCalls, 2, reason: '6 changes in pages of 3');
      expect(replicaB.ofType('payment').length, 5);
      expect(replicaB.records['contract_C1']!.data['remainingPaisa'], 1000000 - 5000);
    });

    test('a pull cut off by the network continues from the last full page', () async {
      // 7 payments over two contracts: 7 payment + 2 contract records.
      for (var i = 1; i <= 7; i++) {
        await outboxA.add(payment(i.isEven ? 'C2' : 'C1', 1000, uid: 'p$i'));
      }
      await pcA.push();
      await authority.process();
      store.failAfterCalls(2);
      await expectLater(pcB.pull(replicaB.apply, pageSize: 3), throwsA(isA<SyncNetworkException>()));
      final seen = replicaB.records.length;
      expect(seen, greaterThan(0));
      expect(seen, 6, reason: 'two full pages arrived before the cut');
      expect(await pcB.pull(replicaB.apply, pageSize: 3), 3,
          reason: 'only what came after the saved cursor');
      expect(replicaB.ofType('payment').length, 7);
    });

    test('offline device catches up: queued payments arrive once the network is back',
        () async {
      await outboxA.add(payment('C1', 100000, uid: 'p1'));
      store.failNext = 1;
      await pcA.push();
      await authority.process();
      expect(await pcB.pull(replicaB.apply), 0);

      await pcA.push();
      await authority.process();
      expect(await pcB.pull(replicaB.apply), 2);
    });
  });
}
// Authored by: Moazzam Samoo
