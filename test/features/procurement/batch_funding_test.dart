import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:path/path.dart' as p;
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/investment.dart';
import 'package:tahir_showroom/app/data/models/purchase_batch.dart';
import 'package:tahir_showroom/app/data/models/supplier.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';
import 'package:tahir_showroom/app/features/procurement/domain/supplier_service.dart';

import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;
  late SupplierService service;
  late InvestmentService invest;
  late Supplier dealer;

  setUp(() async {
    env = await TestEnv.create();
    service = SupplierService();
    invest = InvestmentService();
    dealer = await service.createSupplier('Dealer', '111', '0300');
  });
  tearDown(() => env.dispose());

  Bike bike(String engine, double price) => Bike()
    ..engineNumber = engine
    ..chassisNumber = 'C-$engine'
    ..model = 'Honda'
    ..brand = 'CG125'
    ..color = 'Red'
    ..modelYear = 2025
    ..purchasePrice = price
    ..cashSalePrice = 0
    ..status = BikeStatusEnum.available;

  Future<Investment?> batchRecord(int batchId) => env.isar.investments
      .filter()
      .typeEqualTo(InvestmentTypeEnum.bikePurchase)
      .purchaseBatchIdEqualTo(batchId)
      .findFirst();

  Future<PurchaseBatch> newBatch(List<Bike> bikes) => service.savePurchaseBatch(
        supplier: dealer,
        date: DateTime(2026, 3, 1),
        billImage: null,
        bikes: bikes,
      );

  group('new batch', () {
    test('every bike is funded and the batch purchase record is written', () async {
      await invest.addCapitalInvestment(amount: 300000, date: DateTime(2026));

      final batch = await newBatch([bike('A', 100000), bike('B', 100000)]);

      final saved = await env.isar.bikes.where().findAll();
      expect(saved.map((b) => b.fundedByPersonal), [100000, 100000]);
      expect((await batchRecord(batch.id))!.amount, 200000);
      expect(await invest.getAvailableBalance(), 100000);
    });

    test('a batch above the cash is refused and nothing is saved', () async {
      await invest.addCapitalInvestment(amount: 150000, date: DateTime(2026));

      await expectLater(
        newBatch([bike('A', 100000), bike('B', 100000)]),
        throwsA(isA<InsufficientCashException>()),
      );

      expect(await env.isar.bikes.count(), 0);
      expect(await env.isar.purchaseBatchs.count(), 0);
      expect(await invest.getAvailableBalance(), 150000);
    });

    test('two batches saved at the same time cannot spend the same cash', () async {
      await invest.addCapitalInvestment(amount: 100000, date: DateTime(2026));

      Future<String> buy(String e) => newBatch([bike(e, 60000)])
          .then((_) => 'ok')
          .catchError((Object x) => x is InsufficientCashException ? 'refused' : 'other: $x');

      final results = await Future.wait([buy('A'), buy('B')]);

      expect(results..sort(), ['ok', 'refused']);
      expect(await invest.getAvailableBalance(), 40000);
    });
  });

  group('editing a batch', () {
    Future<PurchaseBatch> edit(PurchaseBatch batch, List<Bike> keep, {List<int> deleted = const [], Supplier? supplier, DateTime? date}) =>
        service.updateFullPurchaseBatch(
          batch: batch,
          newSupplier: supplier ?? dealer,
          newDate: date ?? DateTime(2026, 3, 1),
          bikesToSave: keep,
          deletedBikeIds: deleted,
        ).then((_) => batch);

    test('replacing a funded bike with a same-price bike keeps it fully funded (no free cash)', () async {
      await invest.addCapitalInvestment(amount: 200000, date: DateTime(2026));
      final batch = await newBatch([bike('A', 100000), bike('B', 100000)]);
      expect(await invest.getAvailableBalance(), 0);
      final a = (await env.isar.bikes.where().findAll()).firstWhere((x) => x.engineNumber == 'A');
      final b = (await env.isar.bikes.where().findAll()).firstWhere((x) => x.engineNumber == 'B');

      // remove B, add C at the same price
      await batch.supplier.load();
      await edit(batch, [a, bike('C', 100000)], deleted: [b.id]);

      final c = (await env.isar.bikes.where().findAll()).firstWhere((x) => x.engineNumber == 'C');
      expect(c.fundedByPersonal, 100000);
      expect(await invest.getAvailableBalance(), 0);
      expect((await batchRecord(batch.id))!.amount, 200000);
    });

    test('raising the batch above the free cash is refused and nothing changes', () async {
      await invest.addCapitalInvestment(amount: 150000, date: DateTime(2026));
      final batch = await newBatch([bike('A', 100000)]);
      await batch.supplier.load();
      final a = (await env.isar.bikes.where().findAll()).single;

      a.purchasePrice = 200000; // needs 100k more, only 50k free
      await expectLater(edit(batch, [a]), throwsA(isA<InsufficientCashException>()));

      final fresh = (await env.isar.bikes.get(a.id))!;
      expect(fresh.purchasePrice, 100000);
      expect(fresh.fundedByPersonal, 100000);
      expect(await invest.getAvailableBalance(), 50000);
    });

    test('lowering the batch gives cash back and updates its purchase record', () async {
      await invest.addCapitalInvestment(amount: 100000, date: DateTime(2026));
      final batch = await newBatch([bike('A', 100000)]);
      await batch.supplier.load();
      final a = (await env.isar.bikes.where().findAll()).single;

      a.purchasePrice = 70000;
      await edit(batch, [a]);

      expect(await invest.getAvailableBalance(), 30000);
      expect((await batchRecord(batch.id))!.amount, 70000);
    });

    test('changing the supplier moves the invoice to the new supplier', () async {
      await invest.addCapitalInvestment(amount: 100000, date: DateTime(2026));
      final src = File(p.join(env.root.path, 'bill.jpg'));
      await src.writeAsString('INVOICE');
      final batch = await service.savePurchaseBatch(
        supplier: dealer,
        date: DateTime(2026, 3, 1),
        billImage: src,
        bikes: [bike('A', 100000)],
      );
      await batch.supplier.load();
      final invoice = batch.billImageFilename!;
      final other = await service.createSupplier('Other Dealer', '222', '0301');
      final a = (await env.isar.bikes.where().findAll()).single;

      await edit(batch, [a], supplier: other, date: DateTime(2026, 3, 5));

      final moved = File(await env.fileService.getInvoiceImagePath('Other Dealer', DateTime(2026, 3, 5), invoice));
      final old = File(await env.fileService.getInvoiceImagePath('Dealer', DateTime(2026, 3, 1), invoice));
      expect(await moved.readAsString(), 'INVOICE');
      expect(old.existsSync(), isFalse);
    });
  });
}
