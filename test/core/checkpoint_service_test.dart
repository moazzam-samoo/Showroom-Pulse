import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:path/path.dart' as p;
import 'package:tahir_showroom/app/core/services/checkpoint_service.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';

import '../helpers/test_env.dart';

void main() {
  late TestEnv env;
  late CheckpointService service;

  setUp(() async {
    env = await TestEnv.create();
    service = CheckpointService(env.fileService, env.isarService);
  });

  tearDown(() => env.dispose());

  test('restoreFromCheckpoint stages the file and keeps the live DB open', () async {
    final cp = File(p.join(env.fileService.checkpointPath, 'checkpoint_x.isar'));
    await env.isar.copyToFile(cp.path);

    final ok = await service.restoreFromCheckpoint(cp.path);

    expect(ok, isTrue);
    expect(env.isar.isOpen, isTrue);
    expect(
      File(p.join(env.fileService.stagingPath, 'database', 'default.isar')).existsSync(),
      isTrue,
    );
  });

  test('a staged checkpoint is applied when the database is opened again', () async {
    // checkpoint contains one bike
    await env.addBike(engine: 'FROM-CHECKPOINT', chassis: 'C1');
    final cp = p.join(env.fileService.checkpointPath, 'checkpoint_y.isar');
    await env.isar.copyToFile(cp);
    // live DB diverges after the checkpoint
    await env.isar.writeTxn(() => env.isar.bikes.clear());
    await env.addBike(engine: 'AFTER', chassis: 'C2');

    await service.restoreFromCheckpoint(cp);
    await env.isar.close();
    await env.fileService.applyStagedRestore();
    await env.isarService.init();

    final engines = (await env.isar.bikes.where().findAll()).map((b) => b.engineNumber);
    expect(engines, ['FROM-CHECKPOINT']);
    expect(Directory(env.fileService.stagingPath).existsSync(), isFalse);
    expect(await env.fileService.cloudPublishHoldMarker.readAsString(), 'checkpoint restore',
        reason: 'older data must not go to the cloud until the owner says so');
  });

  test('autoCheckpoint creates a new snapshot after 7 days even if the DB size is unchanged', () async {
    final dbFile = File(p.join(env.fileService.databasePath, 'default.isar'));
    final old = File(p.join(env.fileService.checkpointPath, 'checkpoint_old.isar'));
    await old.writeAsBytes(List.filled(await dbFile.length(), 0));
    await old.setLastModified(DateTime.now().subtract(const Duration(days: 8)));

    await service.autoCheckpoint();

    final cps = await service.getCheckpoints();
    expect(cps.length, 2);
    expect(DateTime.now().difference(cps.first.date).inMinutes, lessThan(5));
  });

  test('autoCheckpoint keeps at most 2 snapshots', () async {
    for (var i = 0; i < 3; i++) {
      final f = File(p.join(env.fileService.checkpointPath, 'checkpoint_$i.isar'));
      await f.writeAsString('x');
      await f.setLastModified(DateTime.now().subtract(Duration(days: 30 + i)));
    }
    await service.autoCheckpoint();
    expect((await service.getCheckpoints()).length, 2);
  });
}
