import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:showroom_sync/showroom_sync.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/publish_state.dart';
import 'package:tahir_showroom/app/features/sync/domain/publisher.dart';

import '../../helpers/test_env.dart';

/// R1: the branch PC publishes only what changed since its last publish,
/// and recovers from offline, cut-off, lost replies and restores.
void main() {
  late TestEnv env;
  late MemorySyncStore cloud;
  const ws = 'ws-ali';
  setUp(() async {
    env = await TestEnv.create();
    cloud = MemorySyncStore();
  });
  tearDown(() => env.dispose());

  Publisher publisher({int chunk = 400, String workspace = ws, File? hold}) =>
      Publisher(env.isar, cloud, workspace: workspace, chunkSize: chunk, holdMarker: hold);

  Future<Map<String, SyncRecord>> cloudRecords([String workspace = ws]) async =>
      {for (final r in await cloud.changesAfter(workspace, 0, limit: 100000)) r.key: r};

  Future<void> addBikes(int n) async {
    for (var i = 0; i < n; i++) {
      await env.addBike(engine: 'E$i', chassis: 'C$i');
    }
  }

  test('the first run publishes every record; a second run publishes nothing', () async {
    await addBikes(3);
    final first = await publisher().run();
    expect((first.published, first.offline), (3, false));
    expect((await cloudRecords()).length, 3);

    final second = await publisher().run();
    expect(second.published, 0);
    expect(await cloud.changeSeq(ws), 3);
  });

  test('an edit publishes only that record, with a new seq', () async {
    await addBikes(3);
    await publisher().run();
    final bike = (await env.isar.bikes.where().findFirst())!..color = 'Blue';
    await env.isar.writeTxn(() => env.isar.bikes.put(bike));

    expect((await publisher().run()).published, 1);
    final r = (await cloudRecords())['bike_${bike.uid}']!;
    expect((r.seq, r.data['color']), (4, 'Blue'));
  });

  test('a deleted row is published once as a tombstone', () async {
    await addBikes(2);
    await publisher().run();
    final bike = (await env.isar.bikes.where().findFirst())!;
    await env.isar.writeTxn(() => env.isar.bikes.delete(bike.id));

    final run = await publisher().run();
    expect((run.published, run.deleted), (1, 1));
    expect((await cloudRecords())['bike_${bike.uid}']!.deleted, isTrue);
    expect((await publisher().run()).published, 0);
  });

  test('offline: nothing is marked as published, and the next run sends it all', () async {
    await addBikes(2);
    cloud.failNext = 1;
    final run = await publisher().run();
    expect((run.published, run.offline), (0, true));

    expect((await publisher().run()).published, 2);
    expect((await cloudRecords()).length, 2);
  });

  test('a connection cut between chunks keeps what was sent and sends the rest next time', () async {
    await addBikes(5);
    // A first run reads changeSeq and what the cloud holds, sends chunk 1, then the cut.
    cloud.failAfterCalls(3);
    final run = await publisher(chunk: 2).run();
    expect((run.published, run.offline), (2, true));

    final next = await publisher(chunk: 2).run();
    expect(next.published, 3);
    expect((await cloudRecords()).length, 5);
    expect(await cloud.changeSeq(ws), 5, reason: 'nothing was sent twice');
  });

  test('a lost reply (the publish went through) is found and not sent again', () async {
    await addBikes(2);
    cloud.loseNextReply = 1;
    expect((await publisher().run()).offline, isTrue);

    final next = await publisher().run();
    expect(next.published, 0);
    expect(await cloud.changeSeq(ws), 2);
  });

  test('after a restore (no local publish state) only real differences are sent', () async {
    await addBikes(3);
    await publisher().run();
    await env.isar.writeTxn(() async {
      await env.isar.publishedRecords.clear();
      await env.isar.publishStates.clear();
    });
    final bike = (await env.isar.bikes.where().findFirst())!..color = 'Purple';
    await env.isar.writeTxn(() => env.isar.bikes.put(bike));

    final run = await publisher().run();
    expect(run.published, 1);
    expect((await cloudRecords())['bike_${bike.uid}']!.data['color'], 'Purple');
  });

  test('a rows-and-state rollback (checkpoint) puts the cloud back in step', () async {
    await addBikes(1);
    await publisher().run();
    final saved = (await env.isar.publishedRecords.where().findAll(), await env.isar.publishStates.where().findAll());
    final bike = (await env.isar.bikes.where().findFirst())!;
    final oldColor = bike.color;
    bike.color = 'Green';
    await env.isar.writeTxn(() => env.isar.bikes.put(bike));
    await publisher().run();

    // Roll the PC back: the old row and the old publish state.
    bike.color = oldColor;
    await env.isar.writeTxn(() async {
      await env.isar.bikes.put(bike);
      await env.isar.publishedRecords.clear();
      await env.isar.publishedRecords.putAll(saved.$1);
      await env.isar.publishStates.putAll(saved.$2);
    });

    expect((await publisher().run()).published, 1);
    expect((await cloudRecords())['bike_${bike.uid}']!.data['color'], oldColor);
  });

  test('if the cloud moves during a round, the publisher compares again and finishes', () async {
    cloud = _MovesOnFirstPublish();
    await addBikes(2);
    final run = await publisher().run();
    expect((run.published, run.offline), (2, false));
    final records = await cloudRecords();
    expect(records.length, 3, reason: 'two bikes and the record of the other writer');
    final again = await publisher().run();
    expect((again.published, again.deleted, again.status), (0, 0, PublishStatus.synced));
  });

  test('a new workspace gets everything again', () async {
    await addBikes(2);
    await publisher().run();
    expect((await publisher(workspace: 'ws-other').run()).published, 2);
    expect((await cloudRecords('ws-other')).length, 2);
  });

  test('two runs at the same time: the newer data wins, never the older snapshot', () async {
    final gate = _GateOnFirstChangeSeq();
    cloud = gate;
    await addBikes(1);
    var bike = (await env.isar.bikes.where().findFirst())!..color = 'Red';
    await env.isar.writeTxn(() => env.isar.bikes.put(bike));

    final first = publisher().run(); // took its snapshot (Red), waits in the cloud
    await gate.entered.future;
    bike = (await env.isar.bikes.where().findFirst())!..color = 'Green';
    await env.isar.writeTxn(() => env.isar.bikes.put(bike));
    final second = publisher().run();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    gate.release.complete();
    await first;
    await second;

    expect((await cloudRecords())['bike_${bike.uid}']!.data['color'], 'Green');
  });

  test('if the cloud keeps moving, the run says "try again", not synced', () async {
    cloud = _AlwaysMoves();
    await addBikes(1);
    final run = await publisher().run();
    expect(run.status, PublishStatus.retryLater);
    expect(run.synced, isFalse);
    expect(run.offline, isFalse);
  });

  test('two rows with the same uid: nothing is sent and the run says why', () async {
    final a = await env.addBike(engine: 'E1', chassis: 'C1');
    final b = await env.addBike(engine: 'E2', chassis: 'C2');
    await env.isar.writeTxn(() async => env.isar.bikes.put((await env.isar.bikes.get(b.id))!..uid = a.uid));

    final run = await publisher().run();
    expect((run.status, run.published), (PublishStatus.duplicateIds, 0));
    expect(await cloud.changeSeq(ws), 0);
  });

  test('after a restore or reset nothing is sent until the owner releases the hold', () async {
    await addBikes(2);
    final hold = File('${env.fileService.rootPath}/cloud_publish_hold')..writeAsStringSync('backup restore');

    final run = await publisher(hold: hold).run();
    expect((run.status, run.published), (PublishStatus.heldAfterRestore, 0));
    expect(run.holdReason, 'backup restore');
    expect(await cloud.changeSeq(ws), 0);

    await Publisher.releaseHold(hold);
    expect((await publisher(hold: hold).run()).published, 2);
  });
}
/// Another writer publishes just before this PC's first publish lands.
class _MovesOnFirstPublish extends MemorySyncStore {
  var _moved = false;
  @override
  Future<int> publish(String workspace, List<SyncRecord> records, {required int afterSeq}) async {
    if (!_moved) {
      _moved = true;
      await super.publish(
          workspace, [const SyncRecord(type: 'note', uid: 'x', branchId: 'B', data: {})],
          afterSeq: afterSeq);
    }
    return super.publish(workspace, records, afterSeq: afterSeq);
  }
}

/// Holds the first changeSeq read until [release] completes.
class _GateOnFirstChangeSeq extends MemorySyncStore {
  final entered = Completer<void>();
  final release = Completer<void>();
  @override
  Future<int> changeSeq(String workspace) async {
    if (!entered.isCompleted) {
      entered.complete();
      await release.future;
    }
    return super.changeSeq(workspace);
  }
}

/// Another writer publishes before every publish of this PC.
class _AlwaysMoves extends MemorySyncStore {
  var _n = 0;
  @override
  Future<int> publish(String workspace, List<SyncRecord> records, {required int afterSeq}) async {
    await super.publish(workspace, [SyncRecord(type: 'note', uid: 'x${_n++}', branchId: 'B', data: const {})],
        afterSeq: await super.changeSeq(workspace));
    return super.publish(workspace, records, afterSeq: afterSeq);
  }
}
// Authored by: Moazzam Samoo
