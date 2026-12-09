import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/core/services/backup_service.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/investment.dart';

import '../helpers/test_env.dart';

void main() {
  late TestEnv env;
  late BackupService backup;

  setUp(() async {
    env = await TestEnv.create();
    backup = BackupService(env.isarService, env.fileService);
  });

  tearDown(() => env.dispose());

  Future<void> roundTrip() async {
    final data = await backup.exportDataAsJson();
    final json = jsonDecode(jsonEncode(data)) as Map<String, dynamic>;
    await env.isar.writeTxn(() => env.isar.clear());
    await backup.deserializeAllData(json);
  }

  test('round-trip keeps bike paper tracking fields', () async {
    final bike = await env.addBike();
    bike
      ..isDealerPapersCollected = true
      ..dealerPapersPromisedDate = DateTime(2026, 3, 1)
      ..isCustomerPapersDelivered = true
      ..customerPapersPromisedDate = DateTime(2026, 4, 2);
    await env.isar.writeTxn(() => env.isar.bikes.put(bike));

    await roundTrip();

    final restored = (await env.isar.bikes.where().findAll()).single;
    expect(restored.isDealerPapersCollected, isTrue);
    expect(restored.dealerPapersPromisedDate, DateTime(2026, 3, 1));
    expect(restored.isCustomerPapersDelivered, isTrue);
    expect(restored.customerPapersPromisedDate, DateTime(2026, 4, 2));
  });

  Future<String> writeBackupZip(
    Map<String, dynamic> data, {
    Map<String, String> extraFiles = const {},
  }) async {
    final archive = Archive();
    void add(String name, List<int> bytes) =>
        archive.addFile(ArchiveFile(name, bytes.length, bytes));
    add('manifest.json', utf8.encode(jsonEncode({'formatVersion': 2})));
    add('data.json', utf8.encode(jsonEncode(data)));
    extraFiles.forEach((name, content) => add(name, utf8.encode(content)));
    final path = p.join(env.root.path, 'test_backup.showroompulse');
    await File(path).writeAsBytes(ZipEncoder().encode(archive)!);
    return path;
  }

  test('import of a corrupt backup keeps existing data and media', () async {
    await env.addBike(engine: 'KEEP-ME', chassis: 'KEEP-CH');
    final media = File(p.join(env.fileService.bikesMediaPath, 'bike_KEEP-ME.jpg'));
    await media.writeAsString('img');

    final zip = await writeBackupZip({
      'bikes': [
        {'id': 1, 'model': 'Honda'} // engineNumber etc. missing -> cast error
      ],
    });

    final ok = await backup.importBackup(zip);

    expect(ok, isFalse);
    expect(env.fileService.cloudPublishHoldMarker.existsSync(), isFalse);
    final bikes = await env.isar.bikes.where().findAll();
    expect(bikes.map((b) => b.engineNumber), ['KEEP-ME']);
    expect(await media.exists(), isTrue);
  });

  Future<String> validZip() => writeBackupZip({
        'bikes': [
          {
            'id': 7, 'engineNumber': 'NEW', 'chassisNumber': 'NEW-CH',
            'model': 'Suzuki', 'brand': 'GS150', 'color': 'Black',
            'modelYear': 2025, 'purchasePrice': 1, 'cashSalePrice': 2,
            'status': 0, 'condition': 0,
            'dateAdded': DateTime(2026).toIso8601String(),
          }
        ],
      });

  group('cloud hold', () {
    tearDown(() => BackupService.debugFailAt = null);

    test('is written before the database is replaced', () async {
      bool? heldWhenSwapped;
      BackupService.debugFailAt = (phase) {
        if (phase == 'media-start') heldWhenSwapped = env.fileService.cloudPublishHoldMarker.existsSync();
      };
      expect(await backup.importBackup(await validZip()), isTrue);
      expect(heldWhenSwapped, isTrue, reason: 'a publish in between would send the restored data unasked');
    });

    test('cannot be written: nothing is restored', () async {
      await env.addBike(engine: 'OLD', chassis: 'OLD-CH');
      Directory(env.fileService.cloudPublishHoldMarker.path).createSync(recursive: true);
      expect(await backup.importBackup(await validZip()), isFalse);
      expect((await env.isar.bikes.where().findAll()).map((b) => b.engineNumber), ['OLD']);
    });

    test('a failed import keeps a hold that was already there', () async {
      await env.fileService.cloudPublishHoldMarker.writeAsString('factory reset');
      final bad = await writeBackupZip({
        'bikes': [
          {'id': 1, 'model': 'Honda'}
        ],
      });
      expect(await backup.importBackup(bad), isFalse);
      expect(await env.fileService.cloudPublishHoldMarker.readAsString(), 'factory reset');
    });
  });

  test('import of a valid backup replaces data and media', () async {
    await env.addBike(engine: 'OLD', chassis: 'OLD-CH');
    final data = {
      'bikes': [
        {
          'id': 7, 'engineNumber': 'NEW', 'chassisNumber': 'NEW-CH',
          'model': 'Suzuki', 'brand': 'GS150', 'color': 'Black',
          'modelYear': 2025, 'purchasePrice': 1, 'cashSalePrice': 2,
          'status': 0, 'condition': 0,
          'dateAdded': DateTime(2026).toIso8601String(),
        }
      ],
    };
    final zip = await writeBackupZip(data,
        extraFiles: {'media/Bikes/bike_NEW.jpg': 'new-img'});

    final ok = await backup.importBackup(zip);

    expect(ok, isTrue);
    expect(await env.fileService.cloudPublishHoldMarker.readAsString(), 'backup restore');
    final bikes = await env.isar.bikes.where().findAll();
    expect(bikes.map((b) => b.engineNumber), ['NEW']);
    final img = File(p.join(env.fileService.bikesMediaPath, 'bike_NEW.jpg'));
    expect(await img.readAsString(), 'new-img');
  });

  group('a failure during the media switch rolls back database AND media (review #3)', () {
    tearDown(() => BackupService.debugFailAt = null);

    for (final phase in ['media-start', 'media-between-renames']) {
      test('failure at $phase', () async {
        await env.addBike(engine: 'OLD', chassis: 'OLD-CH');
        final oldImg = File(p.join(env.fileService.bikesMediaPath, 'bike_OLD.jpg'));
        await oldImg.writeAsString('old-img');
        final zip = await writeBackupZip({
          'bikes': [
            {
              'id': 7, 'engineNumber': 'NEW', 'chassisNumber': 'NEW-CH',
              'model': 'Suzuki', 'brand': 'GS150', 'color': 'Black',
              'modelYear': 2025, 'purchasePrice': 1, 'cashSalePrice': 2,
              'status': 0, 'condition': 0,
              'dateAdded': DateTime(2026).toIso8601String(),
            }
          ],
        }, extraFiles: {'media/Bikes/bike_NEW.jpg': 'new-img'});

        BackupService.debugFailAt = (p) {
          if (p == phase) throw StateError('injected at $p');
        };
        final ok = await backup.importBackup(zip);

        expect(ok, isFalse);
        expect(env.isarService.isar.isOpen, isTrue);
        final bikes = await env.isarService.isar.bikes.where().findAll();
        expect(bikes.map((b) => b.engineNumber), ['OLD']);
        expect(await oldImg.readAsString(), 'old-img');
        expect(File(p.join(env.fileService.bikesMediaPath, 'bike_NEW.jpg')).existsSync(), isFalse);
      });
    }
  });

  test('import ignores archive entries that escape the media folder', () async {
    final name = 'escaped_${DateTime.now().microsecondsSinceEpoch}.txt';
    final escaped = File(p.normalize(p.join(env.root.path, '..', name)));
    final zip = await writeBackupZip({'bikes': []},
        extraFiles: {'media/../../$name': 'pwned'});

    await backup.importBackup(zip);

    final existed = await escaped.exists();
    if (existed) await escaped.delete();
    expect(existed, isFalse);
  });

  test('exportBackupTo writes a backup that importBackup restores', () async {
    await env.addBike(engine: 'EXPORTED', chassis: 'X1');
    final img = File(p.join(env.fileService.bikesMediaPath, 'bike_EXPORTED.jpg'));
    await img.writeAsString('photo');
    final out = p.join(env.root.path, 'out', 'b.showroompulse');

    final path = await backup.exportBackupTo(out);
    expect(path, out);

    // wipe and restore
    await env.isar.writeTxn(() => env.isar.clear());
    await img.delete();
    expect(await backup.importBackup(out), isTrue);

    expect((await env.isar.bikes.where().findAll()).single.engineNumber, 'EXPORTED');
    expect(await img.readAsString(), 'photo');
  });

  test('round-trip keeps the link between an expense and its ledger row', () async {
    await env.isar.writeTxn(() => env.isar.investments.put(Investment()
      ..amount = 5000
      ..date = DateTime(2026, 12, 3)
      ..type = InvestmentTypeEnum.withdrawal
      ..category = InvestmentCategoryEnum.expense
      ..expenseId = 42
      ..returnPersonal = 5000));

    await roundTrip();

    final row = (await env.isar.investments.where().findAll()).single;
    expect(row.expenseId, 42);
    expect(row.returnPersonal, 5000);
  });

  test('round-trip keeps core bike fields and ids', () async {
    final bike = await env.addBike(engine: 'E9', chassis: 'C9', purchase: 90000);
    await roundTrip();
    final restored = await env.isar.bikes.get(bike.id);
    expect(restored, isNotNull);
    expect(restored!.engineNumber, 'E9');
    expect(restored.purchasePrice, 90000);
  });
}
