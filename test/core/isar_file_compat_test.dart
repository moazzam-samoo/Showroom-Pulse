import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:path/path.dart' as p;
import 'package:tahir_showroom/app/data/models/isar_schemas.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/customer.dart';
import 'package:tahir_showroom/app/data/models/expense.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/investment.dart';
import 'package:tahir_showroom/app/data/models/payment.dart';
import 'package:tahir_showroom/app/data/models/purchase_batch.dart';
import 'package:tahir_showroom/app/data/models/sale.dart';
import 'package:tahir_showroom/app/data/models/sales_tax.dart';
import 'package:tahir_showroom/app/data/models/supplier.dart';
import 'package:tahir_showroom/app/data/models/user.dart';
import 'package:tahir_showroom/app/data/models/witness.dart';

import '../helpers/test_env.dart';

/// Shops upgrading the app keep their database file. The file in
/// test/fixtures was written by Isar 3.1.0+1 (the engine before the switch
/// to isar_community); the current engine must open it and read every row.
void main() {
  late TestEnv env;
  setUp(() async => env = await TestEnv.create());
  tearDown(() => env.dispose());

  Future<Isar> openFixture() async {
    final path = env.isar.path!;
    await env.isar.close();
    final gz = File('test/fixtures/isar_3_1_0.isar.gz').readAsBytesSync();
    File(path).writeAsBytesSync(gzip.decode(gz));
    return Isar.open(allSchemas, directory: p.dirname(path), name: 'default');
  }

  test('a database written by Isar 3.1 opens with all its rows', () async {
    final isar = await openFixture();
    try {
      expect(await isar.bikes.count(), 2);
      expect(await isar.customers.count(), 1);
      expect(await isar.sales.count(), 1);
      expect(await isar.installmentContracts.count(), 1);
      expect(await isar.suppliers.count(), 1);
      expect(await isar.purchaseBatchs.count(), 1);
      expect(await isar.expenses.count(), 1);
      expect(await isar.investments.count(), 1);
      expect(await isar.users.count(), 1);
      expect(await isar.witness.count(), 1);

      final bike = await isar.bikes.getByEngineNumber('ENG-31');
      expect(bike, isNotNull);
      expect(bike!.chassisNumber, 'CH-31');

      final contract = (await isar.installmentContracts.where().findFirst())!;
      final payment = (await isar.payments
          .filter()
          .contractIdEqualTo(contract.id)
          .amountEqualTo(12345)
          .findFirst())!;
      expect(payment.paymentDate, DateTime(2026, 2, 5));

      final batch = (await isar.purchaseBatchs.where().findFirst())!;
      await batch.supplier.load();
      expect(batch.supplier.value?.name, 'Fixture Supplier');

      final tax = (await isar.taxConfigs.get(1))!;
      expect(tax.strn, '1234567890123');
      expect(tax.rules.single.key, 'gst');
    } finally {
      await isar.close();
    }
  });

  test('the old file accepts new writes and unique indexes still hold',
      () async {
    final isar = await openFixture();
    try {
      final dup = (await isar.bikes.getByEngineNumber('ENG-31'))!;
      final copy = Bike()
        ..engineNumber = dup.engineNumber
        ..chassisNumber = 'CH-NEW'
        ..model = 'Honda'
        ..brand = 'CD70'
        ..color = 'Red'
        ..modelYear = 2026
        ..purchasePrice = 100000
        ..cashSalePrice = 120000;
      await expectLater(
        isar.writeTxn(() => isar.bikes.put(copy)),
        throwsA(isA<IsarError>()),
      );

      await isar.writeTxn(() => isar.expenses.put(Expense()
        ..category = 'Fuel'
        ..amount = 700
        ..date = DateTime(2026, 3, 1)));
      expect(await isar.expenses.count(), 2);
    } finally {
      await isar.close();
    }
  });
}
// Authored by: Moazzam Samoo
