import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:path/path.dart' as p;
import 'package:tahir_showroom/app/core/services/media_path_repair.dart';
import 'package:tahir_showroom/app/data/models/app_settings.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/witness.dart';

import '../helpers/test_env.dart';

void main() {
  late TestEnv env;

  setUp(() async => env = await TestEnv.create());
  tearDown(() => env.dispose());

  group('FileService.getBikeImagePath', () {
    test('joins a bare filename with the bikes folder', () {
      expect(env.fileService.getBikeImagePath('bike_E1.jpg'),
          p.join(env.fileService.bikesMediaPath, 'bike_E1.jpg'));
    });

    test('maps a stale absolute path from the old data folder to the current one', () {
      final stale = r'C:\Users\x\Documents\TahirShowroom\Media\Bikes\bike_E1.jpg';
      expect(env.fileService.getBikeImagePath(stale),
          p.join(env.fileService.bikesMediaPath, 'bike_E1.jpg'));
    });

    test('keeps an absolute path that still exists', () async {
      final f = File(p.join(env.root.path, 'elsewhere.jpg'));
      await f.writeAsString('x');
      expect(env.fileService.getBikeImagePath(f.path), f.path);
    });
  });

  group('MediaPathRepair', () {
    test('stores bike media as bare filenames', () async {
      final bike = await env.addBike(
        imageFilename: r'C:\old\TahirShowroom\Media\Bikes\bike_ENG1.jpg',
      );
      bike.purchaserCnicFrontFilename = r'C:\old\Media\Bikes\purchaser_cnic_front_ENG1.jpg';
      await env.isar.writeTxn(() => env.isar.bikes.put(bike));

      await MediaPathRepair(env.isar, env.fileService).run();

      final b = (await env.isar.bikes.get(bike.id))!;
      expect(b.imageFilename, 'bike_ENG1.jpg');
      expect(b.purchaserCnicFrontFilename, 'purchaser_cnic_front_ENG1.jpg');
    });

    test('re-points logo and profile picture at the current data folder', () async {
      final logo = File(p.join(env.fileService.mediaPath, 'Settings', 'logo_1.png'));
      await logo.create(recursive: true);
      final settings = AppSettings()
        ..showroomLogoPath = r'C:\Users\x\Documents\TahirShowroom\Media\Settings\logo_1.png';
      await env.isar.writeTxn(() => env.isar.appSettings.put(settings));

      await MediaPathRepair(env.isar, env.fileService).run();

      final s = (await env.isar.appSettings.where().findFirst())!;
      expect(s.showroomLogoPath, logo.path);
    });

    test('copies witness CNIC photos that live outside the app into Media', () async {
      final bike = await env.addBike();
      final customer = await env.addCustomer(cnic: '35201-5555555-5');
      final contract = await env.addContract(bike: bike, customer: customer);
      final outside = File(p.join(env.root.path, 'Downloads', 'IMG_1.jpg'));
      await outside.create(recursive: true);
      await outside.writeAsString('cnic');
      final w = Witness()
        ..fullName = 'W'
        ..cnicNumber = '1'
        ..phoneNumber = '2'
        ..contractId = contract.id
        ..cnicFrontFilename = outside.path;
      await env.isar.writeTxn(() => env.isar.witness.put(w));

      await MediaPathRepair(env.isar, env.fileService).run();

      final saved = (await env.isar.witness.get(w.id))!;
      expect(p.isAbsolute(saved.cnicFrontFilename!), isFalse);
      final inMedia = File(env.fileService
          .getWitnessCnicImagePath(saved.cnicFrontFilename!, customer.cnicNumber));
      expect(await inMedia.readAsString(), 'cnic');
    });
  });
}
