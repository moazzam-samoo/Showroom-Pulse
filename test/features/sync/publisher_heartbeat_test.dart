import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_sync/showroom_sync.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/features/sync/domain/publisher.dart';

import '../../helpers/test_env.dart';

/// Plan Task 1b: after a publish run that ended synced the PC writes its
/// heartbeat (`pcSeenAt`, `pcCloudOn: true`, `publishedSeq`), so the phone
/// only applies copies the PC marked complete.
void main() {
  late TestEnv env;
  late _HeartbeatStore cloud;
  const ws = 'ws-ali';
  setUp(() async {
    env = await TestEnv.create();
    cloud = _HeartbeatStore();
  });
  tearDown(() => env.dispose());

  Publisher publisher({int chunk = 400}) => Publisher(env.isar, cloud, workspace: ws, chunkSize: chunk);

  Future<void> addBikes(int n, {int from = 0}) async {
    for (var i = from; i < from + n; i++) {
      await env.addBike(engine: 'E$i', chassis: 'C$i');
    }
  }

  test('a publish run writes pcSeenAt and pcCloudOn true even with nothing to send', () async {
    await addBikes(2);
    expect((await publisher().run()).synced, isTrue);
    expect(cloud.beats, [(ws, 2)]);

    final again = await publisher().run();
    expect((again.synced, again.published), (true, 0));
    expect(cloud.beats, [(ws, 2), (ws, 2)], reason: 'nothing to send is still a heartbeat');
  });

  test('publishedSeq is written only after a complete round', () async {
    await addBikes(3);
    await publisher(chunk: 1).run();
    expect(cloud.beats.last, (ws, 3));

    await addBikes(3, from: 3);
    cloud.cutAtPublish = 2; // chunk 1 of 3 lands, then the connection is cut
    final cut = await publisher(chunk: 1).run();
    expect((cut.offline, cut.published), (true, 1));
    expect(cloud.beats, [(ws, 3)], reason: 'a cut run writes no heartbeat; publishedSeq stays at 3');
    expect(await cloud.changeSeq(ws), 4);

    cloud.cutAtPublish = null;
    expect((await publisher(chunk: 1).run()).synced, isTrue);
    expect(cloud.beats.last, (ws, 6));
  });

  test('a run that ended retryLater writes nothing', () async {
    await addBikes(1);
    cloud.alwaysMoves = true;
    expect((await publisher().run()).status, PublishStatus.retryLater);
    expect(cloud.beats, isEmpty);
  });

  test('a failed heartbeat does not fail the publish', () async {
    await addBikes(2);
    cloud.failBeat = true;
    final run = await publisher().run();
    expect((run.synced, run.published), (true, 2));
    expect(await cloud.changeSeq(ws), 2);
  });

  test('a store with no heartbeat (old tests, memory) still publishes', () async {
    await addBikes(1);
    final plain = MemorySyncStore();
    expect((await Publisher(env.isar, plain, workspace: ws).run()).published, 1);
    expect(await env.isar.bikes.count(), 1);
  });
}

class _HeartbeatStore extends MemorySyncStore implements WorkspaceStatusWriter {
  final beats = <(String, int?)>[];
  bool failBeat = false;
  bool alwaysMoves = false;
  int? _cutAt;
  var _publishes = 0;

  /// The [n]th publish from now on is cut (null: none).
  set cutAtPublish(int? n) {
    _cutAt = n;
    _publishes = 0;
  }
  var _n = 0;

  @override
  Future<int> publish(String workspace, List<SyncRecord> records, {required int afterSeq}) async {
    _publishes++;
    if (_cutAt != null && _publishes >= _cutAt!) throw const SyncNetworkException('cut');
    if (alwaysMoves) {
      await super.publish(workspace, [SyncRecord(type: 'note', uid: 'x${_n++}', branchId: 'B', data: const {})],
          afterSeq: await super.changeSeq(workspace));
    }
    return super.publish(workspace, records, afterSeq: afterSeq);
  }

  @override
  Future<void> writeHeartbeat(String workspace, {required int? publishedSeq}) async {
    if (failBeat) throw const SyncNetworkException('heartbeat refused');
    beats.add((workspace, publishedSeq));
  }

  @override
  Future<void> writeStatus(String workspace, {bool? cloudOn, String? proofState}) async {}
}
// Authored by: Moazzam Samoo
