import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:path/path.dart' as p;
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/investment.dart';
import 'package:tahir_showroom/app/features/inventory/domain/inventory_service.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';

import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;
  late InventoryService service;
  late InvestmentService invest;

  setUp(() async {
    env = await TestEnv.create();
    service = InventoryService();
    invest = InvestmentService();
  });
  tearDown(() => env.dispose());

  Bike newBike(String engine, String chassis, {double purchase = 150000}) => Bike()
    ..engineNumber = engine
    ..chassisNumber = chassis
    ..model = 'Honda'
    ..brand = 'CG125'
    ..color = 'Red'
    ..modelYear = 2025
    ..purchasePrice = purchase
    ..cashSalePrice = 180000;

  Future<File> sourceImage(String name, String content) async {
    final f = File(p.join(env.root.path, 'src', name));
    await f.create(recursive: true);
    await f.writeAsString(content);
    return f;
  }

  File bikeFile(String name) => File(p.join(env.fileService.bikesMediaPath, name));

  group('duplicates are rejected before any photo is written', () {
    test('same engine number: the existing bike keeps its photo and CNIC images', () async {
      await env.addBike(engine: 'E1', chassis: 'C1', imageFilename: 'bike_E1.jpg');
      await bikeFile('bike_E1.jpg').writeAsString('ORIGINAL PHOTO');
      await bikeFile('purchaser_cnic_front_E1.jpg').writeAsString('ORIGINAL CNIC');

      await expectLater(
        service.addBikeWithMedia(
          newBike('E1', 'OTHER'),
          imageFile: await sourceImage('new.jpg', 'NEW PHOTO'),
          cnicFrontFile: await sourceImage('cnic.jpg', 'NEW CNIC'),
        ),
        throwsA(isA<DuplicateBikeException>()),
      );

      expect(await bikeFile('bike_E1.jpg').readAsString(), 'ORIGINAL PHOTO');
      expect(await bikeFile('purchaser_cnic_front_E1.jpg').readAsString(), 'ORIGINAL CNIC');
      expect(await env.isar.bikes.count(), 1);
    });

    test('same chassis number is rejected too', () async {
      await env.addBike(engine: 'E1', chassis: 'C1');
      await expectLater(
        service.addBikeWithMedia(newBike('E2', 'C1')),
        throwsA(isA<DuplicateBikeException>()),
      );
    });
  });

  group('capital', () {
    test('the bike, its funding and the purchase record are saved together', () async {
      await invest.addCapitalInvestment(amount: 200000, date: DateTime(2026));

      final bike = await service.addBikeWithMedia(newBike('E1', 'C1'), investmentAmount: 150000);

      final saved = (await env.isar.bikes.get(bike.id))!;
      expect(saved.fundedByPersonal, 150000);
      expect(saved.investmentAmount, 150000);
      final rows = await env.isar.investments
          .filter()
          .typeEqualTo(InvestmentTypeEnum.bikePurchase)
          .findAll();
      expect(rows.single.bikeId, bike.id);
      expect(rows.single.amount, 150000);
      expect(await invest.getAvailableBalance(), 50000);
    });

    test('not enough capital: nothing is saved and no photo is left behind', () async {
      await invest.addCapitalInvestment(amount: 100000, date: DateTime(2026));

      await expectLater(
        service.addBikeWithMedia(
          newBike('E1', 'C1'),
          investmentAmount: 150000,
          imageFile: await sourceImage('new.jpg', 'NEW PHOTO'),
        ),
        throwsA(isA<InsufficientCashException>()),
      );

      expect(await env.isar.bikes.count(), 0);
      expect(bikeFile('bike_E1.jpg').existsSync(), isFalse);
      expect(await invest.getAvailableBalance(), 100000);
    });

    test('two bikes bought at the same time cannot spend the same cash', () async {
      await invest.addCapitalInvestment(amount: 100000, date: DateTime(2026));

      Future<String> buy(String engine) => service
          .addBikeWithMedia(newBike(engine, 'CH-$engine', purchase: 60000), investmentAmount: 60000)
          .then((_) => 'ok')
          .catchError((Object e) => e is InsufficientCashException ? 'refused' : 'other: $e');

      final results = await Future.wait([buy('A'), buy('B')]);

      expect(results..sort(), ['ok', 'refused']);
      expect(await env.isar.bikes.count(), 1);
      expect(await invest.getAvailableBalance(), 40000);
    });

    test('a bike bought without capital needs no cash and gets no purchase record', () async {
      final bike = await service.addBikeWithMedia(newBike('E1', 'C1'));
      expect(await env.isar.bikes.get(bike.id), isNotNull);
      expect(await env.isar.investments.count(), 0);
    });
  });

  test('photos are stored as file names in the Bikes folder', () async {
    final bike = await service.addBikeWithMedia(
      newBike('E7', 'C7'),
      imageFile: await sourceImage('pic.jpg', 'PHOTO'),
      cnicBackFile: await sourceImage('back.jpg', 'BACK'),
    );
    final saved = (await env.isar.bikes.get(bike.id))!;
    expect(saved.imageFilename, 'bike_E7.jpg');
    expect(saved.purchaserCnicBackFilename, 'purchaser_cnic_back_E7.jpg');
    expect(await bikeFile('bike_E7.jpg').readAsString(), 'PHOTO');
  });
}
