import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:showroom_sync/showroom_sync.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_upload.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';
import 'package:tahir_showroom/app/features/sync/domain/publisher.dart';

import '../../helpers/test_env.dart';

/// Go Online step "Upload & check": publish everything, read the cloud back
/// and put its totals next to the PC's.
void main() {
  late TestEnv env;
  late MemorySyncStore cloud;
  late InvestmentService invest;
  const ws = 'ws-test01';

  setUp(() async {
    env = await TestEnv.create();
    cloud = MemorySyncStore();
    invest = InvestmentService();
    await invest.addCapitalInvestment(amount: 300000, date: DateTime(2026, 1, 1));
    final bike = await env.addBike(engine: 'E1', chassis: 'C1');
    await env.addBike(engine: 'E2', chassis: 'C2');
    await env.addContract(bike: bike, customer: await env.addCustomer());
  });
  tearDown(() => env.dispose());

  CloudUpload upload(SyncStore store, {File? hold}) =>
      CloudUpload(env.isar, invest, store, workspace: ws, holdMarker: hold, pageSize: 2);

  test('uploads everything, reads it back (in pages) and every total matches', () async {
    final stages = <UploadStage>[];
    final r = await upload(cloud).run(onStage: stages.add);
    expect(r.run.status, PublishStatus.synced);
    expect(r.run.published, greaterThan(4));
    expect(r.rows, isNotEmpty);
    expect(r.allMatch, isTrue, reason: r.rows.where((x) => !x.matches).join('\n'));
    expect(stages, [UploadStage.uploading, UploadStage.checking, UploadStage.done]);
  });

  test('a backup of the PC is saved first (plan §12: backup, then upload)', () async {
    final stages = <UploadStage>[];
    var sentWhenBackedUp = -1;
    final r = await CloudUpload(env.isar, invest, cloud, workspace: ws, pageSize: 2, backup: () async {
      sentWhenBackedUp = (await CloudExportCount.records(cloud, ws));
      return 'C:/backups/go_online.showroompulse';
    }).run(onStage: stages.add);
    expect(sentWhenBackedUp, 0, reason: 'nothing is sent before the backup is saved');
    expect(stages.first, UploadStage.backup);
    expect(r.backupPath, 'C:/backups/go_online.showroompulse');
    expect(r.allMatch, isTrue);
  });

  test('the backup could not be saved: nothing is sent', () async {
    await expectLater(
      CloudUpload(env.isar, invest, cloud, workspace: ws, backup: () async => null).run(),
      throwsA(isA<CloudBackupException>()),
    );
    expect(await CloudExportCount.records(cloud, ws), 0);
  });

  test('a record missing in the cloud is shown, not hidden', () async {
    final r = await upload(_LosesBikeE2()).run();
    expect(r.allMatch, isFalse);
    expect(r.rows.where((x) => !x.matches).map((x) => x.label), ['Bikes in stock']);
  });

  test('no connection: nothing to check, the PC data is not touched', () async {
    final before = await env.isar.bikes.count();
    cloud.failAfterCalls(0);
    final r = await upload(cloud).run();
    expect(r.run.status, PublishStatus.offline);
    expect(r.rows, isEmpty);
    expect(r.allMatch, isFalse);
    expect(await env.isar.bikes.count(), before);
  });

  test('after a restore the upload waits for the owner (hold)', () async {
    final hold = File(p.join(env.root.path, 'cloud_publish_hold'))..writeAsStringSync('backup restore');
    final r = await upload(cloud, hold: hold).run();
    expect((r.run.status, r.run.holdReason), (PublishStatus.heldAfterRestore, 'backup restore'));
    expect(r.rows, isEmpty);
  });
}

/// The cloud answers without bike E2, as if its write was lost.
class _LosesBikeE2 extends MemorySyncStore {
  @override
  Future<List<SyncRecord>> changesAfter(String workspace, int seq, {int limit = 500, Set<String>? branches}) async =>
      (await super.changesAfter(workspace, seq, limit: limit, branches: branches))
          .where((r) => !(r.type == 'bike' && r.data['engineNumber'] == 'E2'))
          .toList();
}

class CloudExportCount {
  static Future<int> records(SyncStore store, String ws) async =>
      (await store.changesAfter(ws, 0, limit: 10000)).length;
}
// Authored by: Moazzam Samoo
