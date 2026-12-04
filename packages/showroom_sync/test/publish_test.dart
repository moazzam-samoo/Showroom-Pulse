import 'package:showroom_sync/showroom_sync.dart';
import 'package:test/test.dart';

import 'helpers.dart';

/// R1: the branch PC is the only writer and publishes records directly,
/// guarded by the workspace changeSeq it last saw.
void main() {
  late MemorySyncStore store;
  setUp(() => store = MemorySyncStore());

  SyncRecord rec(String uid, {bool deleted = false, int v = 1}) =>
      SyncRecord(type: 'bike', uid: uid, branchId: 'SDR', data: {'v': v}, deleted: deleted);

  test('a new workspace starts at changeSeq 0', () async {
    expect(await store.changeSeq(workspace), 0);
  });

  test('publish stamps the next seqs and returns the new changeSeq', () async {
    expect(await store.publish(workspace, [rec('a'), rec('b')], afterSeq: 0), 2);
    expect(await store.publish(workspace, [rec('c')], afterSeq: 2), 3);
    expect(await store.changeSeq(workspace), 3);
    expect((await store.changesAfter(workspace, 0)).map((r) => (r.key, r.seq)),
        [('bike_a', 1), ('bike_b', 2), ('bike_c', 3)]);
  });

  test('a changed or deleted record moves to the end with a new seq', () async {
    await store.publish(workspace, [rec('a'), rec('b')], afterSeq: 0);
    await store.publish(workspace, [rec('a', v: 2), rec('b', deleted: true)], afterSeq: 2);
    final after2 = await store.changesAfter(workspace, 2);
    expect(after2.map((r) => (r.key, r.seq, r.deleted, r.data['v'])),
        [('bike_a', 3, false, 2), ('bike_b', 4, true, 1)]);
  });

  test('a stale changeSeq is refused and nothing is written', () async {
    await store.publish(workspace, [rec('a')], afterSeq: 0);
    await expectLater(store.publish(workspace, [rec('b')], afterSeq: 0),
        throwsA(isA<SeqConflictException>().having((e) => e.actual, 'actual', 1)));
    expect((await store.changesAfter(workspace, 0)).map((r) => r.key), ['bike_a']);
  });

  test('publishing nothing changes nothing', () async {
    expect(await store.publish(workspace, [], afterSeq: 0), 0);
    expect(await store.changeSeq(workspace), 0);
  });

  test('a network failure writes nothing', () async {
    store.failNext = 1;
    await expectLater(store.publish(workspace, [rec('a')], afterSeq: 0), throwsA(isA<SyncNetworkException>()));
    expect(await store.changeSeq(workspace), 0);
  });

  test('a lost reply took effect: the retry sees a conflict at the new seq', () async {
    store.loseNextReply = 1;
    await expectLater(store.publish(workspace, [rec('a')], afterSeq: 0), throwsA(isA<SyncNetworkException>()));
    await expectLater(store.publish(workspace, [rec('a')], afterSeq: 0),
        throwsA(isA<SeqConflictException>().having((e) => e.actual, 'actual', 1)));
  });
}
// Authored by: Moazzam Samoo
