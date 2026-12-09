import 'package:showroom_sync/showroom_sync.dart';
import 'package:sync_spike/live.dart';

/// Q5/Q6 of spike S3: time one payment from PC-A to PC-B through real
/// Firestore, [runs] times, and count billed reads/writes per payment.
/// Writes only to sync_spike/<run> and deletes it afterwards.
Future<void> main(List<String> args) async {
  final runs = args.isEmpty ? 20 : int.parse(args.first);
  final run = await LiveRun.start();
  final store = run.store;
  const ws = 'ws-bench';
  final outbox = MemoryOutbox();
  final pcA = SyncClient(store, workspace: ws, outbox: outbox, cursor: MemoryCursor());
  final pcB = SyncClient(store, workspace: ws, outbox: MemoryOutbox(), cursor: MemoryCursor());
  var remaining = 100000000;
  final authority = BranchAuthority(store, workspace: ws, branchId: 'SDR', handler: (c) {
    remaining -= c.payload['amountPaisa'] as int;
    return CommandOutcome.applied([
      SyncRecord(type: 'payment', uid: c.uid, branchId: 'SDR', data: {'amountPaisa': c.payload['amountPaisa']}),
      SyncRecord(type: 'contract', uid: 'C1', branchId: 'SDR', data: {'remainingPaisa': remaining}),
    ]);
  });

  final push = <int>[], decide = <int>[], pull = <int>[], total = <int>[];
  try {
    for (var i = 0; i < runs; i++) {
      await outbox.add(SyncCommand(
        uid: 'bench-$i',
        type: 'RecordPayment',
        schemaVersion: 1,
        branchId: 'SDR',
        deviceId: 'PC-A',
        payload: {'contract': 'C1', 'amountPaisa': 500000},
        clientTime: DateTime.now().toUtc(),
      ));
      final sw = Stopwatch()..start();
      await pcA.push();
      push.add(sw.elapsedMilliseconds);
      await authority.process();
      decide.add(sw.elapsedMilliseconds - push.last);
      final got = await pcB.pull((_) {});
      if (got != 2) throw StateError('PC-B got $got records');
      pull.add(sw.elapsedMilliseconds - push.last - decide.last);
      total.add(sw.elapsedMilliseconds);
    }
    final r0 = store.reads, w0 = store.writes;
    final sw = Stopwatch()..start();
    for (var i = 0; i < 10; i++) {
      await pcB.pull((_) {});
    }
    final idleMs = sw.elapsedMilliseconds ~/ 10;
    final idleReads = (store.reads - r0) / 10;

    String stats(String name, List<int> v) {
      final s = [...v]..sort();
      return '${name.padRight(8)} median ${s[s.length ~/ 2]} ms, p90 ${s[(s.length * 9) ~/ 10 - 1]} ms, '
          'min ${s.first}, max ${s.last}';
    }

    final perReads = (r0 - 10 * idleReads) / runs, perWrites = w0 / runs;
    print('Runs: $runs payments, PC-A -> Firestore -> branch PC -> PC-B');
    print(stats('push', push));
    print(stats('decide', decide));
    print(stats('pull', pull));
    print(stats('total', total));
    print('Idle poll (nothing new): $idleMs ms, ${idleReads.toStringAsFixed(1)} read(s)');
    print('Per payment: ${perReads.toStringAsFixed(1)} reads, ${perWrites.toStringAsFixed(1)} writes'
        ' (one pulling device; +1 read per extra device per record)');
    print('Conflict retries: ${store.conflictRetries}');
  } finally {
    print('Cleanup: deleted ${await run.cleanUp()} documents, none left.');
  }
}
// Authored by: Moazzam Samoo
